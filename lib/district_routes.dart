import 'collection_schedule.dart';
import 'road_routing.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'district_data.dart';

class DistrictStop {
  String name;
  double lat, lng;
  DistrictStop(this.name, this.lat, this.lng);
  LatLng get point => LatLng(lat, lng);
  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lng': lng};
  factory DistrictStop.fromJson(Map<String, dynamic> m) => DistrictStop(
      m['name'] as String,
      (m['lat'] as num).toDouble(),
      (m['lng'] as num).toDouble());
}

class DistrictRoute {
  final String id, district;
  String name, days, hours, brigadeName;
  final List<DistrictStop> stops;
  DistrictRoute(
      {required this.id,
      required this.district,
      required this.name,
      required this.days,
      required this.hours,
      required this.stops,
      this.brigadeName = 'Sin asignar'});
  List<LatLng> get points => stops.map((s) => s.point).toList(growable: false);
  RoadPath? get road => RoadRouting.lookup(points);
  bool get weekly => CollectionSchedule.useDefault(days, hours);
  String get displayDays => weekly ? CollectionSchedule.days : days;
  String get displayHours => weekly ? CollectionSchedule.hours : hours;

  Map<String, dynamic> toJson() => {
        'id': id,
        'district': district,
        'name': name,
        'days': displayDays,
        'hours': displayHours,
        'brigadeName': brigadeName,
        'stops': stops.map((s) => s.toJson()).toList()
      };
  factory DistrictRoute.fromJson(Map<String, dynamic> json) => DistrictRoute(
      id: json['id'] as String,
      district: json['district'] as String,
      name: json['name'] as String,
      days: json['days'] as String,
      hours: json['hours'] as String,
      brigadeName: (json['brigadeName'] ?? 'Sin asignar').toString(),
      stops: (json['stops'] as List)
          .map(
              (e) => DistrictStop.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList());
}

// Circuitos propuestos de cobertura por sectores; centros y puntos son orientativos.
// No son rutas oficiales ni garantizan cobertura de todas las calles.
List<DistrictRoute> initialDistrictRoutes() => [
      for (final d in cuscoDistricts)
        for (var sector = 0;
            sector <
                ((d.name == 'Ccorca' || d.name == 'Poroy' || d.name == 'Saylla')
                    ? 2
                    : 4);
            sector++)
          _proposedRoute(d, sector),
    ];

DistrictRoute _proposedRoute(DistrictInfo d, int sector) {
  final rural = d.name == 'Ccorca' || d.name == 'Poroy' || d.name == 'Saylla';
  final labels = rural
      ? ['Área central', 'Zona de acceso']
      : ['Noroeste', 'Noreste', 'Suroeste', 'Sureste'];
  final dy =
      rural ? (sector == 0 ? 0.0 : 0.0025) : (sector < 2 ? -0.004 : 0.004);
  final dx =
      rural ? (sector == 0 ? 0.0 : 0.003) : (sector.isEven ? -0.005 : 0.005);
  final radius = rural ? 0.0018 : 0.0027;
  final offsets = <List<int>>[
    [-1, -1],
    [-1, 0],
    [-1, 1],
    [0, 1],
    [0, 0],
    [0, -1],
    [1, -1],
    [1, 0],
    [1, 1]
  ];
  return DistrictRoute(
    id: 'R-PLAN-${d.ubigeo}-$sector',
    district: d.name,
    name: 'Circuito · ${d.name} · ${labels[sector]}',
    days: CollectionSchedule.days,
    hours: CollectionSchedule.hours,
    stops: [
      for (var i = 0; i < offsets.length; i++)
        DistrictStop(
            'Referencia vial ${(i + 1).toString().padLeft(2, '0')} · ${labels[sector]}',
            double.parse(
                (d.lat + dy + offsets[i][0] * radius).toStringAsFixed(6)),
            double.parse(
                (d.lng + dx + offsets[i][1] * radius).toStringAsFixed(6)))
    ],
  );
}

class DistrictRouteStore extends ChangeNotifier {
  final api = Supabase.instance.client;
  List<DistrictRoute> routes = initialDistrictRoutes();
  bool loading = false;
  String? error;
  Future<void> load() async {
    if (api.auth.currentUser == null) {
      routes = initialDistrictRoutes();
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    try {
      final db = await api
          .from('collection_routes')
          .select(
              'id,name,days_label,hours_label,districts(name),brigades(name),collection_points(name,latitude,longitude,position_order)')
          .order('created_at', ascending: true);
      final cloudRoutes = <DistrictRoute>[];
      for (final item in db) {
        final d = item['districts'];
        final stops = ((item['collection_points'] ?? []) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
          ..sort((a, b) => ((a['position_order'] as num?) ?? 0)
              .compareTo((b['position_order'] as num?) ?? 0));
        cloudRoutes.add(DistrictRoute(
            id: item['id'] as String,
            district: d is Map ? (d['name'] ?? '').toString() : '',
            name: (item['name'] ?? '')
                .toString()
                .replaceFirst('PROPUESTA · ', 'Circuito · '),
            days: (item['days_label'] ?? '').toString(),
            hours: (item['hours_label'] ?? '').toString(),
            brigadeName: item['brigades'] is Map
                ? ((item['brigades'] as Map)['name'] ?? 'Sin asignar')
                    .toString()
                : 'Sin asignar',
            stops: [
              for (final p in stops)
                DistrictStop(
                    p['name'] as String,
                    (p['latitude'] as num).toDouble(),
                    (p['longitude'] as num).toDouble())
            ]));
      }
      for (final route in cloudRoutes) {
        if (route.weekly) {
          route.days = CollectionSchedule.days;
          route.hours = CollectionSchedule.hours;
        }
      }
      routes = [...cloudRoutes];
      // Distritos aún sin ruta: trazos visuales de demostración, NO se envían a la nube.
      final available = routes.map((r) => r.district).toSet();
      for (final example in initialDistrictRoutes()) {
        if (!available.contains(example.district)) routes.add(example);
      }
      error = null;
    } catch (e) {
      error = '$e';
      debugPrint('Error rutas: $e');
    }
    loading = false;
    notifyListeners();
  }

  List<DistrictRoute> forDistrict(String name) =>
      routes.where((r) => r.district == name).toList();
  bool isSample(DistrictRoute r) => r.id.startsWith('R-');
  Future<String> _districtId(String name) async {
    final rows =
        await api.from('districts').select('id').eq('name', name).limit(1);
    if (rows.isEmpty) throw StateError('Distrito no encontrado');
    return rows.first['id'] as String;
  }

  Future<void> addRoute(String district, String title) async {
    final did = await _districtId(district);
    await api.from('collection_routes').insert({
      'district_id': did,
      'name': title,
      'status': 'draft',
      'days_label': CollectionSchedule.days,
      'hours_label': CollectionSchedule.hours,
      'created_by': api.auth.currentUser?.id,
    });
    await load();
  }

  Future<void> save(DistrictRoute changed, {bool stopsChanged = false}) async {
    for (final route
        in routes.where((r) => r.id == changed.id && !isSample(r))) {
      await api.from('collection_routes').update({
        'name': route.name,
        'days_label': route.displayDays,
        'hours_label': route.displayHours,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', route.id);
      if (!stopsChanged) continue;
      await api.from('collection_points').delete().eq('route_id', route.id);
      if (route.stops.isNotEmpty) {
        await api.from('collection_points').insert([
          for (var i = 0; i < route.stops.length; i++)
            {
              'route_id': route.id,
              'position_order': i + 1,
              'name': route.stops[i].name,
              'latitude': route.stops[i].lat,
              'longitude': route.stops[i].lng,
            }
        ]);
      }
    }
    await load();
  }

  Future<void> deleteRoute(DistrictRoute route) async {
    if (isSample(route))
      throw StateError('Esta ruta es solo una referencia visual.');
    await api.from('collection_routes').delete().eq('id', route.id);
    await load();
  }

  Future<void> assignRouteBrigade(DistrictRoute route, String name) async {
    if (isSample(route))
      throw StateError('No es posible asignar una ruta visual de ejemplo.');
    String? brigadeId;
    if (name != 'Sin asignar') {
      final did = await _districtId(route.district);
      final rows = await api
          .from('brigades')
          .select('id')
          .eq('district_id', did)
          .eq('name', name)
          .eq('is_active', true)
          .limit(1);
      if (rows.isEmpty)
        throw StateError('Brigada no encontrada en este distrito.');
      brigadeId = (rows.first['id'] as String);
    }
    await api
        .from('collection_routes')
        .update({'brigade_id': brigadeId}).eq('id', route.id);
    await load();
  }

  Future<void> publishRoute(DistrictRoute route) async {
    if (isSample(route))
      throw StateError('No se puede publicar una ruta de ejemplo.');
    await api
        .from('collection_routes')
        .update({'status': 'published'}).eq('id', route.id);
    await load();
  }
}
