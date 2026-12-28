import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// La línea de calles, los accesos ajustados y las referencias originales
/// son datos distintos. Nunca se sustituye la línea por las referencias.
class RoadPath {
  final List<LatLng> line;
  final List<LatLng> stops;
  final double meters;
  const RoadPath(this.line, this.stops, this.meters);
  String get distance => '${(meters / 1000).toStringAsFixed(1)} km';
}

class RoadRouting {
  static const server = String.fromEnvironment('OSRM_BASE_URL',
      defaultValue: 'https://router.project-osrm.org');
  static final Map<String, RoadPath> _builtIn = {};
  static final Map<String, RoadPath> _recent = {};
  static final Map<String, Future<RoadPath?>> _waiting = {};
  static const _distance = Distance();
  static String key(Iterable<LatLng> points) => points
      .map((p) =>
          '${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}')
      .join(';');

  static LatLng _point(dynamic pair) {
    final p = LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble());
    if (!p.latitude.isFinite ||
        !p.longitude.isFinite ||
        p.latitude.abs() > 90 ||
        p.longitude.abs() > 180) {
      throw const FormatException('Coordenada fuera de rango');
    }
    return p;
  }

  static RoadPath _decode(Map data, int count) {
    final line = (data['line'] as List).map(_point).toList(growable: false);
    final stops = (data['stops'] as List).map(_point).toList(growable: false);
    final meters = (data['meters'] as num).toDouble();
    if (line.length < 2 ||
        stops.length != count ||
        meters <= 0 ||
        !meters.isFinite ||
        line.first == line.last && line.every((p) => p == line.first)) {
      throw const FormatException('Trayecto incompleto');
    }
    // Los puntos GeoJSON intermedios y sus accesos deben coincidir en orden.
    var i = 0;
    for (final stop in stops) {
      while (i < line.length &&
          _distance.as(LengthUnit.Meter, stop, line[i]) > 3) {
        i++;
      }
      if (i == line.length)
        throw const FormatException('Parada fuera de la vía');
    }
    return RoadPath(List.unmodifiable(line), List.unmodifiable(stops), meters);
  }

  static Future<void> loadCatalog() async {
    if (_builtIn.isNotEmpty) return;
    try {
      final data =
          jsonDecode(await rootBundle.loadString('assets/roads/cusco.json'))
              as Map;
      for (final entry in data.entries) {
        final k = entry.key as String;
        _builtIn[k] = _decode(entry.value as Map, k.split(';').length);
      }
    } catch (e) {
      debugPrint('Catálogo vial: $e');
    }
  }

  static int get bundledCount => _builtIn.length;
  static RoadPath? lookup(List<LatLng> points) {
    final k = key(points);
    return _builtIn[k] ?? _recent[k];
  }

  static Future<RoadPath?> resolve(List<LatLng> input) {
    if (input.length < 2) return Future.value(null);
    final requested = List<LatLng>.of(input);
    final k = key(requested);
    final saved = lookup(requested);
    if (saved != null) return Future.value(saved);
    return _waiting.putIfAbsent(
        k,
        () => _fetch(requested).then((result) {
              if (result != null) {
                if (_recent.length >= 36) _recent.remove(_recent.keys.first);
                _recent[k] = result;
              }
              return result;
            }).whenComplete(() => _waiting.remove(k)));
  }

  @visibleForTesting
  static RoadPath decodeResponse(Map doc, List<LatLng> points) {
    if (doc['code'] != 'Ok') throw const FormatException('Sin recorrido');
    final row = (doc['routes'] as List).first as Map;
    if (row['geometry']['type'] != 'LineString')
      throw const FormatException('Sin vía');
    final path = _decode({
      'line': row['geometry']['coordinates'],
      'meters': row['distance'],
      'stops': [for (final w in doc['waypoints'] as List) w['location']],
    }, points.length);
    for (int i = 0; i < points.length; i++) {
      if (_distance.as(LengthUnit.Meter, points[i], path.stops[i]) > 220) {
        throw const FormatException('Acceso muy distante');
      }
    }
    return path;
  }

  static DateTime _next = DateTime.fromMillisecondsSinceEpoch(0);
  static Future<RoadPath?> _fetch(List<LatLng> points) async {
    // Una consulta por vez de inicio por segundo; las 26 rutas no usan red.
    final now = DateTime.now();
    final start = _next.isAfter(now) ? _next : now;
    _next = start.add(const Duration(milliseconds: 1150));
    await Future<void>.delayed(start.difference(now));
    final client = http.Client();
    try {
      final coords =
          points.map((p) => '${p.longitude},${p.latitude}').join(';');
      final uri = Uri.parse('$server/route/v1/driving/$coords')
          .replace(queryParameters: {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'false',
        'radiuses': List.filled(points.length, '220').join(';')
      });
      final response = await client.get(uri, headers: {
        'User-Agent': 'CuscoLimpio/8.6 (Flutter)'
      }).timeout(const Duration(seconds: 16));
      if (response.statusCode != 200) return null;
      return decodeResponse(
          jsonDecode(utf8.decode(response.bodyBytes)) as Map, points);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }
}
