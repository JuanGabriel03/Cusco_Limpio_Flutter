import 'package:flutter_test/flutter_test.dart';
import 'package:cusco_limpio_flutter/main.dart';

void main() {
  test('Los reportes DEMO se identifican al restaurar el modelo', () {
    final record = CleanReport.fromJson({
      'id':'demo-001','district':'Santiago','address':'Sector de prueba',
      'description':'Caso simulado', 'type':'Domésticos',
      'photo':'domesticos','status':'Por verificar','priority':'Alta',
      'collector':'Brigada Santiago','isDemo':true,
      'lat':-13.534,'lng':-71.9874,'createdAt':'2026-12-21T11:00:00Z',
    });
    expect(record.isDemo,isTrue);
    expect(record.toJson()['isDemo'],isTrue);
    expect(record.collector,'Brigada Santiago');
    expect(record.status,'Por verificar');
  });
  test('Un reporte ciudadano nuevo nunca se marca DEMO por defecto', () {
    final record=CleanReport(id:'real-001',district:'Cusco',address:'Referencia',
      description:'Reporte ciudadano',type:'Plásticos',photo:'',status:'Pendiente',
      priority:'Media',collector:'Sin asignar',lat:-13.51,lng:-71.97);
    expect(record.isDemo,isFalse);
  });
}
