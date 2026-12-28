import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:cusco_limpio_flutter/road_routing.dart';
import 'package:cusco_limpio_flutter/road_widgets.dart';
import 'package:cusco_limpio_flutter/district_routes.dart';
import 'package:cusco_limpio_flutter/route_matching.dart';
import 'package:cusco_limpio_flutter/collection_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RoadRouting.loadCatalog);
  test('26 circuitos precalculados y 234 accesos en vía, en orden', () async {
    expect(RoadRouting.bundledCount, 26);
    final routes = initialDistrictRoutes();
    for (final r in routes) {
      final road = r.road;
      expect(road, isNotNull, reason: r.name);
      expect(road!.stops, hasLength(r.stops.length));
      expect(road.line.length, greaterThan(r.stops.length), reason: r.name);
      expect(road.line.first, road.stops.first);
      expect(road.line.last, road.stops.last);
      expect(road.meters, greaterThan(0));
      expect(await RoadRouting.resolve(r.points), same(road));
      var index = -1;
      for (int i = 0; i < r.stops.length; i++) {
        index = road.line.indexOf(road.stops[i], index + 1);
        expect(index, greaterThanOrEqualTo(0), reason: '${r.name} / ${i + 1}');
        expect(
            const Distance().as(LengthUnit.Meter, r.points[i], road.stops[i]),
            lessThanOrEqualTo(220));
      }
    }
  });
  test(
      'San Jerónimo Suroeste no utiliza la cuadrícula y no sirve datos obsoletos',
      () {
    final r = initialDistrictRoutes().firstWhere(
        (r) => r.district == 'San Jerónimo' && r.name.contains('Suroeste'));
    expect(r.road!.line.length, greaterThan(9));
    final old = r.points;
    r.stops.first.lat += 0.001;
    expect(r.road, isNull);
    expect(RoadRouting.lookup(old.reversed.toList()), isNull);
  });
  test('Sin ruta o geometría incompleta no se inventan segmentos', () async {
    expect(await RoadRouting.resolve([]), isNull);
    expect(await RoadRouting.resolve([const LatLng(-13.5, -71.9)]), isNull);
    expect(() => RoadRouting.decodeResponse({'code': 'NoRoute'}, []),
        throwsFormatException);
    expect(
        () => RoadRouting.decodeResponse({
              'code': 'Ok',
              'routes': [
                {
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [
                      [-71.98, -13.5],
                      [-71.99, -13.51]
                    ]
                  },
                  'distance': 1200
                }
              ],
              'waypoints': []
            }, initialDistrictRoutes().first.points),
        throwsFormatException);
  });
  test(
      'Las rutas sincronizadas conservan los turnos propios y usan la geometría por ubicación',
      () {
    final source = initialDistrictRoutes().first;
    final copy = DistrictRoute.fromJson({
      ...source.toJson(),
      'id': 'ruta-nube',
      'days': 'Viernes',
      'hours': '16:30'
    });
    expect(copy.road, same(source.road));
    expect(copy.weekly, isFalse);
    expect(copy.displayHours, '16:30');
    expect(copy.displayDays, 'Viernes');
    final path = copy.road!.line;
    final hit = suggestClosestRoute(
        point: path[path.length ~/ 2], district: copy.district, routes: [copy]);
    expect(hit!.distanceMeters, lessThan(1));
    copy.hours = 'POR CONFIRMAR (sin horarios oficiales)';
    copy.days = copy.hours;
    expect(copy.toJson()['hours'], CollectionSchedule.hours);
    expect(copy.toJson()['days'], CollectionSchedule.days);
  });
  test('Semana completa, sin doble turno y horario local de Perú', () {
    final days = [
      for (var day = 1; day <= 7; day++) CollectionSchedule.isMorning(day)
    ];
    expect(days, [true, false, true, false, false, false, false]);
    expect(CollectionSchedule.localTime(DateTime.utc(2026, 12, 29, 2)).weekday,
        DateTime.monday);
    expect(
        CollectionSchedule.useDefault(
            'POR CONFIRMAR (sin horarios oficiales)', ''),
        isTrue);
    expect(CollectionSchedule.useDefault('sábado', '15:00'), isFalse);
  });
  testWidgets(
      'En celular aparecen los dos turnos de cada distrito sin avisos antiguos',
      (tester) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seen = <String>{};
    for (final r in initialDistrictRoutes()) {
      if (!seen.add(r.district)) continue;
      r.days = 'POR CONFIRMAR (sin horarios oficiales)';
      r.hours = r.days;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Padding(
                  padding: const EdgeInsets.all(14), child: PickupHours(r)))));
      expect(find.text('05:00–06:00'), findsOneWidget);
      expect(find.text('21:00'), findsOneWidget);
      expect(find.textContaining('CONFIRMAR'), findsNothing);
      expect(tester.takeException(), isNull);
    }
    expect(seen, hasLength(8));
  });
}
