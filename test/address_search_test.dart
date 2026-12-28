import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/address_search.dart';

void main() {
  testWidgets('Buscador muestra referencia libre y orientación geográfica', (tester) async {
    final controller=TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AddressSearchField(
      controller: controller, district: 'Santiago', onSelect: (_) {}))));
    expect(find.text('Buscar dirección, lugar o referencia'), findsOneWidget);
    expect(find.textContaining('Elige una sugerencia'), findsOneWidget);
  });
}
