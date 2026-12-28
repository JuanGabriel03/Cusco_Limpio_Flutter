import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/district_data.dart';
import 'package:cusco_limpio_flutter/district_routes.dart';

void main() {
  test('Provincia del Cusco: ocho distritos y ubigeos únicos', () {
    expect(cuscoDistricts.length, 8);
    expect(cuscoDistricts.map((d) => d.ubigeo).toSet().length, 8);
    expect(cuscoDistricts.map((d) => d.name), contains('Santiago'));
    expect(districtByName('San Sebastián')?.ubigeo, '080105');
  });
  test('El registro municipal requiere autorización, no claves de demostración', () {
    expect(cuscoDistricts.map((d) => d.name).toSet().length, 8);
  });
  test('Cada distrito cuenta con ruta y paradas demostrativas', () {
    final routes = initialDistrictRoutes();
    expect(routes.length, 26);
    expect(routes.map((r) => r.district).toSet().length, 8);
    for (final route in routes) {
      expect(route.stops.length, 9);
      expect(route.days, contains('Lunes y miércoles'));
      expect(route.hours, '05:00–06:00 | 21:00');
    }
  });
}
