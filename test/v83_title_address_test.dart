import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/main.dart';
import 'package:cusco_limpio_flutter/address_search.dart';

void main() {
  test('Título ciudadano describe la ubicación y tiene tamaño válido', () {
    final title=makeReportTitle('Plásticos','Calle Maruri, Cusco');
    expect(title.toLowerCase(),contains('plásticos'));
    expect(title,contains('Maruri'));
    expect(title.length,lessThanOrEqualTo(180));
  });
  test('El encabezado no exhibe el UUID completo ni prefijos DEMO', () {
    final report=CleanReport(id:'dcf9b347-40b1-4484',district:'Cusco',address:'Plaza',
      description:'Prueba de residuos',type:'Domésticos',photo:'escena_residuos',
      title:'[DEMO] Bolsas acumuladas',status:'Pendiente',priority:'Alta',
      collector:'Sin asignar',lat:-13.5,lng:-71.97,isDemo:true);
    expect(displayReportTitle(report),'Bolsas acumuladas');
  });
  test('No se sustituye Maruri por el centro del Cusco', () {
    expect(addressMatchesQuery('Calle Maruri','Centro de Cusco'),isFalse);
    expect(addressMatchesQuery('Calle Maruri','Calle Maruri, Cusco'),isTrue);
    expect(addressMatchesQuery('Av Velasco Astete','Centro San Sebastián'),isFalse);
    expect(addressMatchesQuery('Av Velasco Astete','Avenida Velasco Astete'),isTrue);
  });
}
