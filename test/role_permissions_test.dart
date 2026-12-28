import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/main.dart';

// V8.6: el propietario de un registro lo vincula Supabase con citizen_id.
// Verificar la separación entre usuarios requiere una prueba con RLS en servidor.
void main() {
  test('El historial conserva los datos visibles del caso tras serializarlo',
      () {
    final r = demoReports().first;
    final restored = CleanReport.fromJson(r.toJson());
    expect(restored.id, r.id);
    expect(restored.title, r.title);
    expect(restored.createdAt, r.createdAt);
    expect(restored.collector, r.collector);
    expect(restored.status, r.status);
  });

  test('Las dos etiquetas municipales se distinguen de un recolector', () {
    expect(roleFromProfile('municipality'), UserRole.municipal);
    expect(roleFromProfile('municipal'), UserRole.municipal);
    expect(roleFromProfile('collector'), UserRole.collector);
    expect(roleFromProfile('citizen'), UserRole.citizen);
  });

  test('Un perfil sin rol reconocido no obtiene controles de personal', () {
    for (final value in ['unknown', ' ', 'superadmin']) {
      expect(roleFromProfile(value), UserRole.citizen);
    }
  });
}
