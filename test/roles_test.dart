import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/main.dart';

void main() {
  test('Los cuatro roles se identifican correctamente', () {
    expect(roleFromProfile('citizen'), UserRole.citizen);
    expect(roleFromProfile('municipality'), UserRole.municipal);
    expect(roleFromProfile('municipal'), UserRole.municipal);
    expect(roleFromProfile('collector'), UserRole.collector);
    expect(roleFromProfile('admin'), UserRole.admin);
  });
  test('Un rol imprevisto no obtiene privilegios de municipalidad', () {
    expect(roleFromProfile(''), UserRole.citizen);
    expect(roleFromProfile('superuser'), UserRole.citizen);
  });
  test('Las etiquetas de perfiles son distintas', () {
    expect(UserRole.values.map(roleName).toSet().length, 4);
  });
}
