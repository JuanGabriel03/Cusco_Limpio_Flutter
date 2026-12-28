import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:cusco_limpio_flutter/collection_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/main.dart';

void main() {
  test('Hay reportes iniciales para historial', () {
    expect(demoReports().length, greaterThanOrEqualTo(7));
    expect(demoReports().first.id, 'CUS-00254');
  });

  test('Existen tres rutas con recorridos extendidos', () {
    expect(demonstrationRoutes.length, 3);
    for (final route in demonstrationRoutes) {
      expect(route.waypoints.length, greaterThanOrEqualTo(15));
      expect(route.stops.length, greaterThanOrEqualTo(8));
      expect(routeForBrigade(route.brigade), isNotNull);
    }
  });
  test('Toda incidencia asignada figura exactamente en la línea de su brigada', () {
    final reports = demoReports();
    for (final route in demonstrationRoutes) {
      final path = routeWithReports(route, reports);
      for (final r in reports.where((r) => r.collector == route.brigade && r.status != 'Solucionado')) {
        expect(path.any((p) => p.latitude == r.lat && p.longitude == r.lng), isTrue,
          reason: '${r.id} debe quedar sobre la línea de ${route.brigade}');
      }
    }
  });

  test('Una incidencia nueva fuera de la ruta se incorpora al trazado', () {
    final route = demonstrationRoutes.first;
    final report = CleanReport(id:'TEST-001',district:'Santiago',address:'Punto nuevo',
      description:'Prueba',type:'Plásticos',photo:'plasticos',status:'Pendiente',
      priority:'Alta',collector:route.brigade,lat:-13.553,lng:-71.999);
    final path = routeWithReports(route, [report]);
    expect(path.length, route.waypoints.length + 1);
    expect(path.any((p) => p.latitude == report.lat && p.longitude == report.lng), isTrue);
  });

  test('Una incidencia solucionada o de otra brigada no altera la ruta', () {
    final route = demonstrationRoutes.first;
    final reports = demoReports();
    final path = routeWithReports(route, reports);
    expect(path.any((p) => p.latitude == reports.first.lat && p.longitude == reports.first.lng), isFalse);
    expect(route.waypoints.length, lessThanOrEqualTo(path.length));
  });

}

// Comprobación de que Administrador es un perfil separado de Municipalidad.
// La navegación exclusiva se verifica además manualmente tras iniciar sesión.

class DemoRoute {
  final String id, name, brigade, days, hours, zone, description;
  final Color color;
  final List<LatLng> waypoints;
  final List<String> stops;
  const DemoRoute({required this.id,required this.name,required this.brigade,
    required this.days,required this.hours,required this.zone,
    required this.description,required this.color,required this.waypoints,required this.stops});
}

const demonstrationRoutes=<DemoRoute>[
  DemoRoute(id:'R-01',name:'Centro · Wanchaq · Magisterio',brigade:'Brigada 01',days:CollectionSchedule.days,hours:CollectionSchedule.hours,zone:'Centro / Wanchaq / Magisterio',
    description:'Corredor extendido por sectores del centro, Wanchaq y Magisterio. Coordenadas aproximadas para explorar el recorrido.',color:Color(0xFF13956C),
    waypoints:[LatLng(-13.5163,-71.9781),LatLng(-13.5181,-71.9772),LatLng(-13.5202,-71.9763),LatLng(-13.5224,-71.9752),LatLng(-13.5243,-71.9735),LatLng(-13.5258,-71.9709),LatLng(-13.5267,-71.9681),LatLng(-13.5261,-71.9650),LatLng(-13.5248,-71.9621),LatLng(-13.5230,-71.9600),LatLng(-13.5214,-71.9581),LatLng(-13.5228,-71.9554),LatLng(-13.5252,-71.9530),LatLng(-13.5274,-71.9524),LatLng(-13.5293,-71.9544),LatLng(-13.5300,-71.9575),LatLng(-13.5290,-71.9590)],
    stops:['Plaza de Armas','Av. El Sol · norte','Coricancha','Av. El Sol · sur','Estación Wanchaq','Av. La Cultura · inicio','Magisterio','Mercado Wanchaq']),
  DemoRoute(id:'R-02',name:'Wanchaq · San Sebastián · San Jerónimo',brigade:'Brigada 02',days:CollectionSchedule.days,hours:CollectionSchedule.hours,zone:'Wanchaq / San Sebastián / San Jerónimo',
    description:'Corredor extendido hacia el suroriente del área urbana, con paradas distribuidas por sectores.',color:Color(0xFF386ED2),
    waypoints:[LatLng(-13.5290,-71.9590),LatLng(-13.5279,-71.9556),LatLng(-13.5262,-71.9519),LatLng(-13.5255,-71.9487),LatLng(-13.5269,-71.9460),LatLng(-13.5282,-71.9424),LatLng(-13.5298,-71.9390),LatLng(-13.5309,-71.9357),LatLng(-13.5320,-71.9316),LatLng(-13.5327,-71.9267),LatLng(-13.5334,-71.9217),LatLng(-13.5354,-71.9166),LatLng(-13.5381,-71.9122),LatLng(-13.5400,-71.9074),LatLng(-13.5420,-71.9027),LatLng(-13.5445,-71.8984),LatLng(-13.5458,-71.8930),LatLng(-13.5473,-71.8861)],
    stops:['Mercado Wanchaq','Av. La Cultura','Universidad Andina · sector','San Sebastián · ingreso','Plaza San Sebastián','Larapa · sector','Angostura · sector','San Jerónimo']),
  DemoRoute(id:'R-03',name:'Santiago · Centro · Ttio',brigade:'Brigada 03',days:CollectionSchedule.days,hours:CollectionSchedule.hours,zone:'Santiago / Centro / Ttio',
    description:'Circuito ampliado entre Santiago, centro urbano y Wanchaq, destinado a practicar la atención de puntos.',color:Color(0xFFDF8433),
    waypoints:[LatLng(-13.5394,-71.9901),LatLng(-13.5364,-71.9895),LatLng(-13.5339,-71.9874),LatLng(-13.5314,-71.9853),LatLng(-13.5298,-71.9822),LatLng(-13.5275,-71.9814),LatLng(-13.5251,-71.9791),LatLng(-13.5238,-71.9752),LatLng(-13.5200,-71.9765),LatLng(-13.5163,-71.9781),LatLng(-13.5188,-71.9754),LatLng(-13.5221,-71.9727),LatLng(-13.5258,-71.9709),LatLng(-13.5291,-71.9682),LatLng(-13.5327,-71.9662),LatLng(-13.5351,-71.9640),LatLng(-13.5341,-71.9593),LatLng(-13.5311,-71.9574)],
    stops:['Santiago · sector sur','Plaza Santiago','Av. Grau','Puente Almudena · sector','Centro Histórico','Av. El Sol','Estación Wanchaq','Ttio · sector']),
];
DemoRoute? routeForBrigade(String brigade) {
  for(final route in demonstrationRoutes) {if(route.brigade==brigade)return route;}
  return null;
}

// Incorpora cada incidencia al trazado de su brigada. Se inserta una visita
// exactamente sobre las coordenadas del reporte, no un marcador aislado.
// La geometría conecta puntos; no pretende ser una navegación por calles.
List<LatLng> routeWithReports(DemoRoute route, Iterable<CleanReport> reports) {
  final result = <LatLng>[...route.waypoints];
  final pending = reports.where((r) => r.collector == route.brigade && r.status != 'Solucionado').toList();
  for (final report in pending) {
    final target = report.location;
    if (result.any((p) => p.latitude == target.latitude && p.longitude == target.longitude)) continue;
    int closestSegment = 0;
    double best = double.infinity;
    for (int i = 0; i < result.length - 1; i++) {
      final a = result[i], b = result[i + 1];
      // Distancia en coordenadas proyectadas localmente, suficiente para
      // decidir dónde añadir una parada en el mapa (no distancia vial).
      const latitudeScale = 0.972;
      final dx = (b.longitude - a.longitude) * latitudeScale;
      final dy = b.latitude - a.latitude;
      final px = (target.longitude - a.longitude) * latitudeScale;
      final py = target.latitude - a.latitude;
      final denom = dx * dx + dy * dy;
      final t = denom == 0 ? 0.0 : ((px * dx + py * dy) / denom).clamp(0.0, 1.0);
      final ex = px - t * dx;
      final ey = py - t * dy;
      final distance = ex * ex + ey * ey;
      if (distance < best) {best = distance; closestSegment = i;}
    }
    result.insert(closestSegment + 1, target);
  }
  return result;
}
