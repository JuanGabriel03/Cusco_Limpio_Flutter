import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cusco_limpio_flutter/route_matching.dart';
import 'package:cusco_limpio_flutter/district_routes.dart';

DistrictRoute sampleRoute({String id = '123', String district = 'Santiago'}) =>
    DistrictRoute(
      id: id,
      district: district,
      name: 'Circuito Santiago A',
      days: 'Lunes a viernes',
      hours: '07:00 - 10:00',
      brigadeName: 'Brigada Santiago',
      stops: [
        DistrictStop('Inicio', -13.5300, -71.9880),
        DistrictStop('Fin', -13.5300, -71.9800)
      ],
    );

void main() {
  test('punto sobre el tramo está muy cerca de la ruta', () {
    final route = sampleRoute();
    final distance =
        distanceToRouteMeters(const LatLng(-13.5300, -71.9840), route.points);
    expect(distance, lessThan(2));
  });
  test('sin trazado no inventa una calle entre paradas', () {
    final route = sampleRoute();
    final match = suggestClosestRoute(
        point: const LatLng(-13.5305, -71.984),
        district: 'Santiago',
        routes: [route]);
    expect(match!.isNear, isFalse);
    expect(match.distanceMeters, greaterThan(400));
  });
  test('clasifica como próximo sin reasignar datos', () {
    final route = sampleRoute();
    final match = suggestClosestRoute(
        point: const LatLng(-13.5305, -71.9879),
        district: 'Santiago',
        routes: [route]);
    expect(match, isNotNull);
    expect(match!.isNear, isTrue);
    expect(match.hasAssignedBrigade, isTrue);
    expect(routeMatchExplanation(match),
        allOf(contains('Circuito'), isNot(contains('confirmación'))));
  });
  test('reporte distante se clasifica para atención extraordinaria', () {
    final route = sampleRoute();
    final match = suggestClosestRoute(
        point: const LatLng(-13.543, -71.99),
        district: 'Santiago',
        routes: [route]);
    expect(match, isNotNull);
    expect(match!.isNear, isFalse);
    expect(routeMatchExplanation(match), contains('extraordinaria'));
  });
  test('no sugiere un circuito de otro distrito ni una muestra local', () {
    expect(
        suggestClosestRoute(
            point: const LatLng(-13.5301, -71.982),
            district: 'Santiago',
            routes: [
              sampleRoute(district: 'Cusco'),
              sampleRoute(id: 'R-PLAN-1')
            ]),
        isNull);
  });
}
