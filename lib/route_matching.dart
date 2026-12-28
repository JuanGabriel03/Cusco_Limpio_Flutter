import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'district_routes.dart';

/// Resultado cartográfico orientativo. No equivale a una ruta aprobada por la
/// municipalidad ni confirma que un camión pueda transitar por el tramo.
class RouteMatch {
  final DistrictRoute route;
  final double distanceMeters;
  final double thresholdMeters;
  const RouteMatch(
      {required this.route,
      required this.distanceMeters,
      required this.thresholdMeters});

  bool get isNear => distanceMeters <= thresholdMeters;
  bool get hasAssignedBrigade =>
      route.brigadeName.trim().isNotEmpty && route.brigadeName != 'Sin asignar';
  int get roundedDistance => distanceMeters.round();
}

/// Proyección local equirectangular en metros para segmentos de menos de unos
/// kilómetros. Un punto puede estar cerca de una parada o de un tramo entre dos
/// paradas; se utiliza la distancia mínima real al segmento, no la del centro
/// del distrito. Para una ruta larga o la navegación utilizar una red vial.
double distanceToRouteMeters(LatLng target, List<LatLng> stops) {
  if (stops.isEmpty) return double.infinity;
  final latRad = target.latitude * math.pi / 180;
  final scaleX = 111320.0 * math.cos(latRad);
  const scaleY = 110540.0;
  double px(LatLng p) => (p.longitude - target.longitude) * scaleX;
  double py(LatLng p) => (p.latitude - target.latitude) * scaleY;
  double closest = double.infinity;
  for (var i = 0; i < stops.length; i++) {
    final a = stops[i];
    final ax = px(a), ay = py(a);
    final bx = i + 1 < stops.length ? px(stops[i + 1]) : ax;
    final by = i + 1 < stops.length ? py(stops[i + 1]) : ay;
    final dx = bx - ax, dy = by - ay;
    final denominator = dx * dx + dy * dy;
    final t = denominator == 0
        ? 0.0
        : ((-ax * dx - ay * dy) / denominator).clamp(0.0, 1.0);
    final distance =
        math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2));
    if (distance < closest) closest = distance;
  }
  return closest;
}

/// Compara solo las rutas conocidas del distrito: se evita asociar un reporte
/// a otra municipalidad. La sugerencia no cambia la brigada asignada.
RouteMatch? suggestClosestRoute({
  required LatLng point,
  required String district,
  required Iterable<DistrictRoute> routes,
  double urbanThresholdMeters = 300,
  double ruralThresholdMeters = 500,
}) {
  final rural = {'Ccorca', 'Poroy', 'Saylla'}.contains(district);
  final threshold = rural ? ruralThresholdMeters : urbanThresholdMeters;
  RouteMatch? best;
  for (final route in routes) {
    if (route.district != district || route.stops.isEmpty) continue;
    // Si las rutas reales no han llegado, no fingimos cobertura con ejemplos
    // locales generados en memoria.
    if (route.id.startsWith('R-PLAN-')) continue;
    final geometry = route.road;
    // Si aún no se ha calculado un camino, comparar accesos individuales:
    // no inventar cobertura en manzanas entre paradas.
    final value = geometry == null
        ? route.points
            .map((s) => distanceToRouteMeters(point, [s]))
            .reduce(math.min)
        : distanceToRouteMeters(point, geometry.line);
    if (best == null || value < best.distanceMeters) {
      best = RouteMatch(
          route: route, distanceMeters: value, thresholdMeters: threshold);
    }
  }
  return best;
}

String routeMatchExplanation(RouteMatch? match) {
  if (match == null) {
    return 'Sin circuitos del distrito cargados. La municipalidad debe revisar la asignación.';
  }
  if (!match.isNear) {
    return 'Atención extraordinaria sugerida: el punto está a unos ${match.roundedDistance} m del circuito más cercano.';
  }
  final name = match.route.name;
  final brigade =
      match.hasAssignedBrigade ? ' · ${match.route.brigadeName}' : '';
  return 'Circuito habitual cercano sugerido: $name$brigade · aprox. ${match.roundedDistance} m.';
}
