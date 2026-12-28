import 'package:flutter_test/flutter_test.dart';
import '../lib/main.dart';

void main() {
  final sample=CleanReport(
    id:'a5af5b67-56cd-754f-42b7-b3c738ee4381',
    title:'[DEMO] [DEMO] Residuos en Santiago',
    district:'Santiago',
    address:'[DEMO] [DEMO] Sector de referencia aproximado - Santiago',
    description:'Reporte de residuos de prueba para comprobar el flujo.',
    type:'Domésticos',photo:'sin_foto',status:'Asignado',
    priority:'Alta',collector:'Brigada Santiago',
    lat:-13.534,lng:-71.9874,
  );
  test('no se duplica la etiqueta en el título',() {
    expect(displayReportTitle(sample),'Residuos en Santiago');
  });
  test('se limpia el prefijo repetido de dirección',() {
    expect(displayReportAddress(sample),'Sector de referencia aproximado - Santiago');
  });
  test('el registro de prueba conserva su brigada y prioridad',() {
    expect(sample.collector,'Brigada Santiago');
    expect(sample.status,'Asignado');
    expect(sample.priority,'Alta');
  });
}
