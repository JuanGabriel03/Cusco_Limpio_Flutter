import 'road_widgets.dart';
import 'district_data.dart';
import 'district_routes.dart';
import 'route_matching.dart';
import 'road_routing.dart';
import 'auth.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'address_search.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RoadRouting.loadCatalog();
  const projectUrl = String.fromEnvironment('SUPABASE_URL');
  const clientKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (projectUrl.isEmpty || clientKey.isEmpty) {
    runApp(const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SafeArea(child: Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('Configura Supabase antes de iniciar. Consulta el README y ejecuta flutter run --dart-define-from-file=config/local.json.'),
      )))),
    ));
    return;
  }
  await Supabase.initialize(
    url: projectUrl,
    publishableKey: clientKey,
  );
  runApp(const CuscoLimpioApp());
}
const _green = Color(0xFF176B52);
const _dark = Color(0xFF103D32);
const _background = Color(0xFFF5F8F4);
const _center = LatLng(-13.525, -71.962);
// Proveedor opcional: flutter run --dart-define=CARTO_BASEMAP_KEY=...;
// sin clave, se utiliza OpenStreetMap para no romper instalaciones existentes.
const _cartoKey=String.fromEnvironment('CARTO_BASEMAP_KEY');
const _tileUrl=_cartoKey==''
  ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
  : 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png?key=$_cartoKey';
const _tileCredits=_cartoKey==''?'© OpenStreetMap contributors':'© OpenStreetMap contributors · © CARTO';


// Fotografías reales se guardan como archivo local y las muestras usan assets.
Widget reportPhoto(String source, {double height=100, double? width, BoxFit fit=BoxFit.cover}) {
  if (source.startsWith('https://')) {
    return Image.network(source,height:height,width:width,fit:fit,
      errorBuilder:(_,__,___)=>const Icon(Icons.broken_image_outlined));
  }
  if (source.startsWith('data:')) {
    try {return Image.memory(base64Decode(source.substring(5)),height:height,width:width,fit:fit);} catch (_) {return const Icon(Icons.broken_image_outlined);}
  }
  if (source.startsWith('file:') && !kIsWeb) {
    return Image.file(File(source.substring(5)), height:height, width:width, fit:fit,
      errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined)));
  }
  if(source=='sin_foto' || source.isEmpty){
    return Container(height:height,width:width,color:const Color(0xFFE5EFE9),
      child:const Center(child:Icon(Icons.image_not_supported_outlined,size:32,color:Color(0xFF7E9A8A))));
  }
  return Image.asset('assets/images/$source.jpg',height:height,width:width,fit:fit,
    errorBuilder:(_,__,___)=>Container(height:height,width:width,color:const Color(0xFFE5EFE9),
      child:const Center(child:Icon(Icons.image_not_supported_outlined))));
}

class CleanReport {
  final String id, district, address, description, type, photo, title;
  String status, priority, collector;
  final bool isDemo;
  final double lat, lng;
  final DateTime createdAt;
  CleanReport({required this.id, required this.district, required this.address,
    required this.description, required this.type, required this.photo,
    String? title,
    required this.status, required this.priority, required this.collector,
    this.isDemo=false, required this.lat, required this.lng, DateTime? createdAt}):title=title??'Reporte de $type',createdAt=createdAt??DateTime(2026,10,20);
  LatLng get location => LatLng(lat,lng);
  Map<String,dynamic> toJson() => {'id':id,'district':district,'address':address,
    'description':description,'type':type,'photo':photo,'title':title,'status':status,
    'priority':priority,'collector':collector,'isDemo':isDemo,'lat':lat,'lng':lng,'createdAt':createdAt.toIso8601String()};
  factory CleanReport.fromJson(Map<String,dynamic> m) => CleanReport(
    id:m['id'] as String,district:m['district'] as String,address:m['address'] as String,
    description:m['description'] as String,type:m['type'] as String,photo:m['photo'] as String,title:m['title']?.toString(),
    status:m['status'] as String,priority:m['priority'] as String,
    collector:m['collector'] as String,isDemo:m['isDemo']==true,lat:(m['lat'] as num).toDouble(),lng:(m['lng'] as num).toDouble(),createdAt:DateTime.tryParse((m['createdAt']??'').toString())??DateTime(2026,10,20));
}

class CollectionEvidence {
  final String? imageUrl;
  final String note;
  final DateTime? visitedAt;
  const CollectionEvidence({this.imageUrl,required this.note,this.visitedAt});
}

List<CleanReport> demoReports() => [
  CleanReport(createdAt:DateTime(2026,10,12,9,25),id:'CUS-00254', district:'Wanchaq', address:'Av. La Cultura', description:'Bolsas de residuos acumuladas junto a la vereda.',type:'Domésticos',photo:'domesticos',status:'Solucionado',priority:'Alta',collector:'Brigada 01',lat:-13.5218,lng:-71.9564),
  CleanReport(createdAt:DateTime(2026,10,13,15),id:'CUS-00255', district:'Wanchaq', address:'Cerca del mercado Wanchaq',description:'Botellas y envolturas cerca de la zona comercial.',type:'Plásticos',photo:'plasticos',status:'En atención',priority:'Media',collector:'Brigada 02',lat:-13.529,lng:-71.959),
  CleanReport(createdAt:DateTime(2026,10,15,10),id:'CUS-00256', district:'San Sebastián',address:'Plaza de San Sebastián',description:'Escombros sobre la vía pública.',type:'Escombros',photo:'escombros',status:'Pendiente',priority:'Alta',collector:'Sin asignar',lat:-13.5305,lng:-71.9362),
  CleanReport(createdAt:DateTime(2026,10,17,8),id:'CUS-00257', district:'Cusco',address:'Av. El Sol',description:'Restos de alimentos cerca de contenedores.',type:'Orgánicos',photo:'domesticos',status:'En verificación',priority:'Baja',collector:'Brigada 03',lat:-13.5238,lng:-71.9752),
  CleanReport(createdAt:DateTime(2026,10,19,12),id:'CUS-00258',district:'San Jerónimo',address:'Avenida principal de San Jerónimo',description:'Residuos dispersos al costado de la avenida.',type:'Domésticos',photo:'domesticos',status:'Pendiente',priority:'Media',collector:'Sin asignar',lat:-13.5473,lng:-71.8861),
  CleanReport(createdAt:DateTime(2026,10,21,17),id:'CUS-00259',district:'Santiago',address:'Zona urbana de Santiago',description:'Botellas plásticas en la vía.',type:'Plásticos',photo:'plasticos',status:'En atención',priority:'Media',collector:'Brigada 03',lat:-13.5339,lng:-71.9874),
  CleanReport(createdAt:DateTime(2026,10,24,11),id:'CUS-00260',district:'Cusco',address:'Centro Histórico de Cusco',description:'Acumulación de residuos domésticos.',type:'Domésticos',photo:'domesticos',status:'Pendiente',priority:'Alta',collector:'Brigada 01',lat:-13.5163,lng:-71.9781),
];

String displayReportTitle(CleanReport r){
  final title=r.title.replaceFirst(RegExp(r'^(\[DEMO\]\s*)+',caseSensitive:false),'').trim();
  if(title.isNotEmpty && title.toLowerCase()!='reporte de residuos')return title;
  final address=r.address.trim();
  return address.isEmpty?'Reporte de ${r.type}': 'Reporte de ${r.type} · $address';
}

String displayReportAddress(CleanReport r){
  final clean=r.address.replaceFirst(RegExp(r'^(\[DEMO\]\s*)+',caseSensitive:false),'').trim();
  return clean.isEmpty?'Sin dirección registrada':clean;
}

String makeReportTitle(String type,String address){
  final trimmed=address.trim();
  final firstPart=trimmed.length>85?trimmed.substring(0,85):trimmed;
  final base='Residuos de ${type.toLowerCase()}';
  final candidate=firstPart.isEmpty?base:'$base en $firstPart';
  return candidate.length>180?candidate.substring(0,180):candidate;
}

class DataStore extends ChangeNotifier {
  final api=Supabase.instance.client;
  List<CleanReport> reports=[];
  final Set<String> collected={};
  final Map<String,String> proofPaths={};
  final Map<String,String> proofNotes={};
  final Map<String,String> districtIds={};
  bool loaded=false;
  bool _reloadQueued=false;
  Future<void>? _activeLoad;
  int _accountVersion=0;
  final Map<String,List<String>> brigadesByDistrict={};
  String? error;
  DateTime? lastSynced;
  Future<void> load() {
    if(_activeLoad!=null){_reloadQueued=true;return _activeLoad!;}
    final completer=Completer<void>();
    _activeLoad=completer.future;
    () async {
      try{
        do {
          _reloadQueued=false;
          await _loadOnce();
        } while(_reloadQueued && api.auth.currentUser!=null);
      }catch(e){debugPrint('No se pudo actualizar reportes: $e');}
      finally{
        _activeLoad=null;
        completer.complete();
      }
    }();
    return completer.future;
  }
  // Conserva temporalmente filas recién insertadas mientras llegan consultas anteriores.
  final Set<String> _recentCreatedIds={};
  int _photoLoadEpoch=0;
  void clearForAccountChange(){
    ++_accountVersion;
    ++_photoLoadEpoch;
    reports=[];collected.clear();proofPaths.clear();proofNotes.clear();districtIds.clear();brigadesByDistrict.clear();_recentCreatedIds.clear();
    lastSynced=null;loaded=false;error=null;
    notifyListeners();
  }
  Future<void> _loadOnce() async {
    final version=_accountVersion;
    final userId=api.auth.currentUser?.id;
    if(userId==null){clearForAccountChange();loaded=true;notifyListeners();return;}
    try {
      // Cargar primero los datos esenciales: las fotos no deben bloquear cifras y lista.
      final districtRows=await api.from('districts').select('id,name');
      final ids={for(final d in districtRows)(d['name'] as String):(d['id'] as String)};
      final rows=await api.from('reports')
        .select('id,title,district_id,address_text,description,waste_type,status,priority,is_demo,latitude,longitude,created_at,districts(name),brigades(name)')
        .order('created_at',ascending:false);
      if(api.auth.currentUser?.id!=userId||version!=_accountVersion)return;
      final loadedReports=<CleanReport>[];
      for(final item in rows){
        final wasteKind=(item['waste_type']??'').toString().toLowerCase();
        final fallbackPhoto=item['is_demo']==true
          ? ((item['status']=='resolved'||item['status']=='verifying')?'escena_recoleccion':
              wasteKind.contains('escom')?'escombros':
              wasteKind.contains('plast')?'escena_contenedor':'escena_residuos')
          :'sin_foto';
        final district=item['districts'];
        final brigade=item['brigades'];
        loadedReports.add(CleanReport(
          id:(item['id']??'').toString(),
          district:district is Map?(district['name']??'').toString():'',
          address:(item['address_text']??'').toString(),
          description:(item['description']??'').toString(),
          title:(item['title']??'Reporte de residuos').toString(),
          type:(item['waste_type']??'other').toString(),
          photo:fallbackPhoto,
          status:_uiStatus((item['status']??'pending').toString()),
          priority:_uiPriority((item['priority']??'medium').toString()),
          isDemo:item['is_demo']==true,
          collector:brigade is Map?(brigade['name']??'Sin asignar').toString():'Sin asignar',
          lat:(item['latitude'] as num).toDouble(),lng:(item['longitude'] as num).toDouble(),
          createdAt:DateTime.tryParse((item['created_at']??'').toString())??DateTime.now(),
        ));
      }
      // No sobrescribir un nuevo reporte si había una consulta iniciada antes del INSERT.
      final remoteIds=loadedReports.map((r)=>r.id).toSet();
      final provisional=reports.where((r)=>_recentCreatedIds.contains(r.id) && !remoteIds.contains(r.id));
      for(final id in remoteIds){_recentCreatedIds.remove(id);}
      if(version!=_accountVersion)return;
      districtIds..clear()..addAll(ids);
      reports=[...provisional,...loadedReports]..sort((a,b)=>b.createdAt.compareTo(a.createdAt));
      lastSynced=DateTime.now();error=null;loaded=true;
      notifyListeners(); // Mostrar contadores y lista YA, sin esperar fotografías.
      final epoch=++_photoLoadEpoch;
      // Las fotografías se solicitan DESPUÉS de mostrar lista y contadores.
      unawaited(_loadPhotoPaths(userId,epoch,version));
      // Brigadas por distrito para mostrar opciones reales de asignación.
      try{
        final brigadeRows=await api.from('brigades')
          .select('name,district_id').eq('is_active',true);
        if(api.auth.currentUser?.id==userId && version==_accountVersion){
          brigadesByDistrict.clear();
          for(final br in brigadeRows){
            final name=(br['name']??'').toString();
            final did=(br['district_id']??'').toString();
            for(final entry in districtIds.entries){
              if(entry.value==did && name.isNotEmpty){
                brigadesByDistrict.putIfAbsent(entry.key,()=>[]).add(name);
              }
            }
          }
          notifyListeners();
        }
      }catch(e){debugPrint('Brigadas pendientes: $e');}
      try{
        final visits=await api.from('collection_visits').select('report_id,note,photo_path,visited_at');
        if(api.auth.currentUser?.id==userId && version==_accountVersion){
          collected..clear()..addAll(visits.map((v)=>(v['report_id']??'').toString()));
          proofPaths.clear();proofNotes.clear();
          for(final visit in visits){
            final id=(visit['report_id']??'').toString();
            final path=(visit['photo_path']??'').toString();
            if(id.isNotEmpty && path.isNotEmpty)proofPaths[id]=path;
            proofNotes[id]=(visit['note']??'').toString();
          }
          notifyListeners();
        }
      }catch(e){debugPrint('Visitas aún no sincronizadas: $e');}
    }catch(e){
      if(version!=_accountVersion)return;
      error='$e';loaded=true;notifyListeners();
      debugPrint('Error cargando reportes: $e');
    }
  }
  Future<void> _loadPhotoPaths(String userId,int epoch,int version) async {
    try{
      final items=await api.from('report_photos')
        .select('report_id,object_path').limit(500);
      if(api.auth.currentUser?.id!=userId || version!=_accountVersion || epoch!=_photoLoadEpoch)return;
      for(final row in items){
        final reportId=(row['report_id']??'').toString();
        final path=(row['object_path']??'').toString();
        if(reportId.isNotEmpty && path.isNotEmpty){
          unawaited(_fetchReportPhoto(reportId,path,userId,epoch));
        }
      }
    }catch(e){debugPrint('Fotos pendientes de carga: $e');}
  }
  Future<void> _fetchReportPhoto(String id,String path,String userId,int epoch) async {
    try{
      final signed=await api.storage.from('report-evidence').createSignedUrl(path,3600);
      if(api.auth.currentUser?.id!=userId || epoch!=_photoLoadEpoch)return;
      final index=reports.indexWhere((r)=>r.id==id);
      if(index<0)return;
      final current=reports[index];
      reports[index]=CleanReport(
        id:current.id,district:current.district,address:current.address,
        description:current.description,type:current.type,photo:signed,title:current.title,
        status:current.status,priority:current.priority,collector:current.collector,
        isDemo:current.isDemo,lat:current.lat,lng:current.lng,
        createdAt:current.createdAt);
      notifyListeners();
    }catch(e){debugPrint('Fotografía no disponible aún: $e');}
  }
  String _uiStatus(String code)=>switch(code){
    'verifying'=>'Por verificar','assigned'=>'Asignado','in_progress'=>'En atención',
    'resolved'=>'Solucionado','rejected'=>'Rechazado',_=>'Pendiente'};
  String _uiPriority(String code)=>switch(code){'high'=>'Alta','low'=>'Baja',_=>'Media'};
  String _codeStatus(String text)=>switch(text){
    'Por verificar'=>'verifying','Asignado'=>'assigned','En atención'=>'in_progress','Solucionado'=>'resolved','Rechazado'=>'rejected',_=>'pending'};
  Future<void> add(CleanReport report) async {
    final user=api.auth.currentUser;
    if(user==null)throw StateError('Debes iniciar sesión.');
    String? did=districtIds[report.district];
    if(did==null){
      final district=await api.from('districts').select('id')
        .eq('name',report.district).single();
      did=(district['id']??'').toString();
      if(did.isEmpty)throw StateError('Distrito no registrado.');
      districtIds[report.district]=did;
    }
    final row=await api.from('reports').insert({
      'citizen_id':user.id,'district_id':did,
      'title':report.title,
      'description':report.description,'waste_type':report.type,
      'address_text':report.address,'latitude':report.lat,'longitude':report.lng,
    }).select('id').single();
    final id=row['id'] as String;
    // La fila ya fue confirmada por Supabase: reflejarla inmediatamente,
    // mientras se sube la fotografía. Evitar esperar una recarga completa.
    _recentCreatedIds.add(id);
    reports=[CleanReport(id:id,district:report.district,address:report.address,
      description:report.description,type:report.type,photo:report.photo,title:report.title,
      status:'Pendiente',priority:'Media',collector:'Sin asignar',lat:report.lat,
      lng:report.lng,createdAt:DateTime.now()),...reports.where((r)=>r.id!=id)]
      ..sort((a,b)=>b.createdAt.compareTo(a.createdAt));
    lastSynced=DateTime.now();notifyListeners();
    try {
      Uint8List bytes;
      if(report.photo.startsWith('file:')) {
        bytes=await File(report.photo.substring(5)).readAsBytes();
      } else if(report.photo.startsWith('data:')) {
        bytes=base64Decode(report.photo.substring(5));
      } else {throw StateError('Fotografía requerida');}
      if(bytes.length>10*1024*1024)throw StateError('La fotografía supera 10 MB');
      final path='${user.id}/$id/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await api.storage.from('report-evidence').uploadBinary(path,bytes,
        fileOptions:const FileOptions(contentType:'image/jpeg',upsert:false));
      await api.from('report_photos').insert({'report_id':id,'uploaded_by':user.id,'object_path':path});
    }catch(e){
      // El reporte queda registrado para evitar pérdida; la foto puede reintentarse en una versión posterior.
      await load();
      throw StateError('Reporte creado, pero no se pudo subir la fotografía: $e');
    }
    // Refrescar fotos/datos sin bloquear la navegación del ciudadano.
    unawaited(load());
  }
  Future<void> status(CleanReport report,String value) async {
    if(report.status=='Solucionado'||report.status=='Rechazado') throw StateError('Este reporte ya está cerrado.');
    if(value=='Solucionado' && !await hasEvidence(report.id)) {
      throw StateError('El recolector debe adjuntar una fotografía de atención antes del cierre.');
    }
    if(value=='Por verificar' && !collected.contains(report.id)) {
      throw StateError('Solo una visita registrada puede pasar a verificación.');
    }
    if(value=='En atención' && report.collector=='Sin asignar') {
      throw StateError('Asigna primero una brigada.');
    }
    await api.from('reports').update({'status':_codeStatus(value),
      'resolved_at':value=='Solucionado'?DateTime.now().toUtc().toIso8601String():null,
      'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',report.id).select('id').single();
    report.status=value; if(value=='Solucionado')report.status='Solucionado';notifyListeners();unawaited(load());
  }
  Future<void> assign(CleanReport report,String brigade) async {
    if(collected.contains(report.id)||report.status=='Solucionado'||report.status=='Rechazado')throw StateError('Este reporte ya fue atendido o cerrado; no se puede reasignar.');
    String? id;
    if(brigade!='Sin asignar') {
      final did=districtIds[report.district];
      if(did==null)throw StateError('Distrito no encontrado');
      final rows=await api.from('brigades').select('id').eq('district_id',did).eq('name',brigade).limit(1);
      if(rows.isEmpty)throw StateError('Brigada no encontrada en este distrito');
      id=rows.first['id'] as String;
    }
    await api.from('reports').update({'brigade_id':id,'status':id==null?'pending':'assigned',
      'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',report.id).select('id').single();
    report.collector=brigade;report.status=id==null?'Pendiente':'Asignado';notifyListeners();unawaited(load());
  }
  /// Un recolector solo inicia casos que la municipalidad asignó a su brigada.
  Future<void> startCollection(CleanReport report) async {
    if(report.status!='Asignado')throw StateError('El reporte debe estar asignado.');
    await api.from('reports').update({
      'status':'in_progress','updated_at':DateTime.now().toUtc().toIso8601String(),
    }).eq('id',report.id).eq('status','assigned').select('id').single();
    report.status='En atención';notifyListeners();unawaited(load());
  }

  Future<bool> hasEvidence(String reportId) async {
    if((proofPaths[reportId]??'').isNotEmpty)return true;
    final rows=await api.from('collection_visits')
      .select('photo_path').eq('report_id',reportId).limit(1);
    if(rows.isEmpty)return false;
    final path=(rows.first['photo_path']??'').toString();
    if(path.isEmpty)return false;
    proofPaths[reportId]=path;
    return true;
  }

  Future<CollectionEvidence?> evidenceFor(String reportId) async {
    final rows=await api.from('collection_visits')
      .select('photo_path,note,visited_at').eq('report_id',reportId).limit(1);
    if(rows.isEmpty)return null;
    final row=rows.first;
    final path=(row['photo_path']??'').toString();
    String? url;
    if(path.isNotEmpty){
      url=await api.storage.from('collection-evidence').createSignedUrl(path,3600);
    }
    return CollectionEvidence(imageUrl:url,note:(row['note']??'').toString(),
      visitedAt:DateTime.tryParse((row['visited_at']??'').toString()));
  }

  /// La foto se carga primero; solo después se registra la visita.
  /// Así se evita pasar a verificación con una foto que no pudo subirse.
  Future<void> submitCollectionEvidence(CleanReport report,XFile photo,String note) async {
    if(report.status!='En atención'&&report.status!='Por verificar'){
      throw StateError('Debes iniciar la atención de la tarea antes de subir la evidencia.');
    }
    final uid=api.auth.currentUser?.id;
    if(uid==null)throw StateError('Inicia sesión.');
    final text=note.trim();
    if(text.length<10)throw StateError('Describe la atención realizada con al menos 10 caracteres.');
    final bytes=await photo.readAsBytes();
    if(bytes.isEmpty || bytes.length>10*1024*1024){
      throw StateError('La fotografía debe tener un tamaño de hasta 10 MB.');
    }
    final png=bytes.length>8&&bytes[0]==137&&bytes[1]==80&&bytes[2]==78&&bytes[3]==71;
    final webp=bytes.length>12&&String.fromCharCodes(bytes.sublist(8,12))=='WEBP';
    final extension=png?'png':webp?'webp':'jpg';
    final mime=png?'image/png':webp?'image/webp':'image/jpeg';
    final path='$uid/${report.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await api.storage.from('collection-evidence').uploadBinary(path,bytes,
      fileOptions:FileOptions(contentType:mime,upsert:false));
    final existing=await api.from('collection_visits')
      .select('id').eq('report_id',report.id).limit(1);
    if(existing.isEmpty){
      await api.from('collection_visits').insert({
        'report_id':report.id,'collector_id':uid,'note':text,'photo_path':path,
      });
    }else{
      await api.from('collection_visits').update({'note':text,'photo_path':path})
        .eq('id',existing.first['id']).select('id').single();
    }
    collected.add(report.id);proofPaths[report.id]=path;proofNotes[report.id]=text;
    report.status='Por verificar';notifyListeners();unawaited(load());
  }
  Future<void> reset() async {await load();}
}

class CuscoLimpioApp extends StatefulWidget {
  const CuscoLimpioApp({super.key});
  @override State<CuscoLimpioApp> createState()=>_CuscoLimpioAppState();
}
class _CuscoLimpioAppState extends State<CuscoLimpioApp> {
  final store=DataStore();
  final districtRoutes=DistrictRouteStore();
  final auth=DemoAuth();
  String? _lastUserId;
  final _navigatorKey=GlobalKey<NavigatorState>();
  bool _recoveryDialogOpen=false;
  @override void initState(){
    super.initState();
    auth.addListener(_onAuthChanged);
    auth.initialize();
  }
  void _onAuthChanged(){
    if(auth.recoveryRequired && !_recoveryDialogOpen){
      _recoveryDialogOpen=true;
      WidgetsBinding.instance.addPostFrameCallback((_)=>_showRecoveryDialog());
    }
    final id=auth.current?.id;
    if(id==_lastUserId)return;
    _lastUserId=id;
    store.clearForAccountChange();
    if(id!=null){
      store.load();
      districtRoutes.load();
    }
  }
  Future<void> _showRecoveryDialog() async {
    final context=_navigatorKey.currentContext;
    if(context==null){_recoveryDialogOpen=false;return;}
    final controller=TextEditingController();
    String? error;
    await showDialog<void>(context:context,barrierDismissible:false,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
        title:const Text('Establecer nueva contraseña'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          const Text('Tu correo fue verificado. Escribe una contraseña nueva para terminar la recuperación.'),
          const SizedBox(height:12),
          TextField(controller:controller,obscureText:true,
            decoration:const InputDecoration(labelText:'Nueva contraseña',border:OutlineInputBorder())),
          if(error!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(error!,style:const TextStyle(color:Colors.red))),
        ]),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Después')),
          FilledButton(onPressed:()async{
            if(controller.text.length<8){update(()=>error='Mínimo 8 caracteres.');return;}
            try{
              await Supabase.instance.client.auth.updateUser(UserAttributes(password:controller.text));
              if(ctx.mounted)Navigator.pop(ctx);
            }catch(e){update(()=>error='$e');}
          },child:const Text('Actualizar contraseña'))],
      )));
    controller.dispose();auth.recoveryRequired=false;_recoveryDialogOpen=false;
  }
  @override void dispose(){auth.removeListener(_onAuthChanged);store.dispose();districtRoutes.dispose();auth.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'Cusco Limpio',navigatorKey:_navigatorKey,debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:_green),scaffoldBackgroundColor:const Color(0xFFF3F8F5),
      appBarTheme:const AppBarTheme(backgroundColor:_background,foregroundColor:_dark,centerTitle:false),
      cardTheme:CardThemeData(color:Colors.white,elevation:1,shadowColor:const Color(0x170E7059),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:const BorderSide(color:Color(0xFFE1EAE3))))),
    home:AnimatedBuilder(animation:auth,builder:(context,_) {
      if(!auth.ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
      return auth.current==null?EntryPage(auth:auth):AppShell(key:ValueKey(auth.current!.id),store:store,auth:auth,districtRoutes:districtRoutes);
    }));
}

enum UserRole {citizen,municipal,collector,admin}
String roleName(UserRole role)=>switch(role){UserRole.citizen=>'Ciudadano',UserRole.municipal=>'Municipalidad',UserRole.collector=>'Recolector',UserRole.admin=>'Administrador'};
UserRole roleFromProfile(String dbRole)=>switch(dbRole){
  'admin'=>UserRole.admin,
  'municipality'||'municipal'=>UserRole.municipal,
  'collector'=>UserRole.collector,
  _=>UserRole.citizen,
};


class AppShell extends StatefulWidget {
  final DataStore store;
  final DemoAuth auth;
  final DistrictRouteStore districtRoutes;
  const AppShell({super.key,required this.store,required this.auth,required this.districtRoutes});
  @override State<AppShell> createState()=>_AppShellState();
}
class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  RealtimeChannel? _reportsChannel;
  RealtimeChannel? _routesChannel;
  Timer? _refreshTimer;
  Future<void> _refreshAll() async {
    if (!mounted || Supabase.instance.client.auth.currentUser==null) return;
    await Future.wait([widget.store.load(),widget.districtRoutes.load()]);
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed){_refreshAll();widget.auth.refreshCurrent();}
  }
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if(mounted)unawaited(_refreshAll()); });
    _refreshTimer=Timer.periodic(const Duration(seconds:30),(_)=>_refreshAll());
    _routesChannel=Supabase.instance.client.channel('cusco-routes-${DateTime.now().microsecondsSinceEpoch}')
      .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'collection_routes',callback:(_){widget.districtRoutes.load();})
      .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'collection_points',callback:(_){widget.districtRoutes.load();})
      .subscribe();
    _reportsChannel=Supabase.instance.client.channel('cusco-reports-${DateTime.now().microsecondsSinceEpoch}')
      .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'reports',
        callback:(payload){widget.store.load();})
      .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'collection_visits',
        callback:(payload){widget.store.load();}).subscribe();
  }
  @override void dispose(){
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    if(_routesChannel!=null){Supabase.instance.client.removeChannel(_routesChannel!);}
    if(_reportsChannel!=null){Supabase.instance.client.removeChannel(_reportsChannel!);}
    super.dispose();
  }
  int tab=0;
  @override Widget build(BuildContext context){
    final user=widget.auth.current!;
    final role=roleFromProfile(user.role);
    final municipalDistrict=role==UserRole.municipal ? user.district : null;
    final labels=[role==UserRole.admin?'Panel admin':role==UserRole.municipal?'Panel municipal':role==UserRole.collector?'Mi jornada':'Inicio','Mapa','Reportes','Rutas',role==UserRole.collector?'Mis puntos':role==UserRole.citizen?'Mi cuenta':role==UserRole.admin?'Usuarios':'Gestión'];
    final icons=[Icons.home_outlined,Icons.map_outlined,Icons.report_outlined,Icons.alt_route,role==UserRole.collector?Icons.route:role==UserRole.citizen?Icons.person_outline:role==UserRole.admin?Icons.people_outline:Icons.settings_outlined];
    return Scaffold(
      appBar:AppBar(titleSpacing:8,title:const Row(children:[
          CircleAvatar(radius:16,backgroundColor:Color(0xFFE0F4E8),child:ClipOval(child:Image(image:AssetImage('assets/images/icono_cusco_limpio.png'),fit:BoxFit.cover,width:32,height:32))),
          SizedBox(width:6),Flexible(child:Text('Cusco Limpio',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)))
        ]),
        actions:[PopupMenuButton<String>(tooltip:'Sesión y cuenta',
          onSelected:(option){if(option=='logout'){widget.auth.signOut();}else{setState(()=>tab=4);}},
          itemBuilder:(_)=>[PopupMenuItem(value:'profile',child:Text(user.name)),const PopupMenuItem(value:'logout',child:Row(children:[Icon(Icons.logout),SizedBox(width:9),Text('Cerrar sesión')]))],
          child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Chip(avatar:const Icon(Icons.verified_user_outlined,size:17),label:Text(roleName(role)))))]),
      body:SafeArea(child:AnimatedBuilder(
        animation:Listenable.merge([widget.store,widget.districtRoutes]),
        builder:(context,child){
          // Construir las pantallas DENTRO del AnimatedBuilder. Antes se reusaban
          // los mismos widgets y los indicadores no se refrescaban hasta cambiar de pestaña.
          final screens=<Widget>[
      role==UserRole.admin?AdminHome(store:widget.store,auth:widget.auth,userName:user.name,onNavigate:(i)=>setState(()=>tab=i)):role==UserRole.municipal?MunicipalHome(store:widget.store,district:user.district,userName:user.name,onNavigate:(i)=>setState(()=>tab=i)):role==UserRole.collector?CollectorHome(store:widget.store,brigade:user.brigade,userName:user.name,onNavigate:(i)=>setState(()=>tab=i)):HomeView(store:widget.store,role:role,userName:user.name,district:municipalDistrict,onNavigate:(i)=>setState(()=>tab=i)),
      ReportsMapView(store:widget.store, district:municipalDistrict),
      ReportsView(store:widget.store,role:role,district:municipalDistrict),
      DistrictRoutesView(store:widget.districtRoutes,reportsStore:widget.store,district:municipalDistrict,canEdit:role==UserRole.municipal),
      role==UserRole.collector?CollectorView(store:widget.store,brigade:user.brigade,routesStore:widget.districtRoutes):
        role==UserRole.citizen?AccountView(user:user,auth:widget.auth,store:widget.store):role==UserRole.admin?AdminDashboard(store:widget.store,auth:widget.auth):ManagementView(store:widget.store,role:role,district:municipalDistrict,routesStore:widget.districtRoutes),
    ];
          return Column(children:[
          if(widget.store.error!=null)Material(
            color:const Color(0xFFFFF2DD),
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),
              child:Row(children:[
                const Icon(Icons.wifi_off_outlined,color:Color(0xFF9B5316),size:19),
                const SizedBox(width:8),
                const Expanded(child:Text('Datos no sincronizados. Revisa Internet y Supabase.',style:TextStyle(fontSize:12))),
                TextButton(onPressed:_refreshAll,child:const Text('Reintentar')),
              ]))),
          if(!widget.store.loaded && widget.store.reports.isEmpty)
            const LinearProgressIndicator(minHeight:2),
          Expanded(child:IndexedStack(index:tab,children:screens)),
        ]);
        })),
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i){setState(()=>tab=i);_refreshAll();},destinations:[
        for(int i=0;i<5;i++)NavigationDestination(icon:Icon(icons[i]),label:labels[i]),
      ]),
    );
  }
}


// Panel exclusivo de Administrador: supervisión y control global.
// No asigna ni resuelve reportes; esa operación corresponde a Municipalidad.
class AdminHome extends StatelessWidget {
  final DataStore store;
  final DemoAuth auth;
  final String userName;
  final ValueChanged<int> onNavigate;
  const AdminHome({super.key,required this.store,required this.auth,required this.userName,required this.onNavigate});
  @override Widget build(BuildContext context) {
    final active=store.reports.where((r)=>r.status!='Solucionado').length;
    final unassigned=store.reports.where((r)=>r.collector=='Sin asignar' && r.status!='Solucionado').length;
    final registered=auth.users.length;
    final municipal=auth.users.where((u)=>u.role=='municipality'||u.role=='municipal').length;
    final collectors=auth.users.where((u)=>u.role=='collector').length;
    return ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(23),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[Color(0xFF132D45),Color(0xFF315F83)])),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Row(children:[Icon(Icons.admin_panel_settings,color:Colors.white,size:36),SizedBox(width:12),Expanded(child:Text('PANEL DEL ADMINISTRADOR',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.w800,letterSpacing:1.1)))]),
          const SizedBox(height:12),Text('Bienvenido, ${userName.trim().isEmpty ? 'Administrador' : userName.trim().split(' ').first}',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w900,color:Colors.white)),
          const SizedBox(height:7),const Text('Supervisión de los ocho distritos de Cusco. Gestiona el personal y consulta el estado general sin intervenir en la operación diaria.',style:TextStyle(color:Colors.white)),
          const SizedBox(height:14),FilledButton.icon(onPressed:()=>onNavigate(4),icon:const Icon(Icons.manage_accounts_outlined),label:const Text('Administrar usuarios y brigadas')),
        ])),
      const SizedBox(height:14),Wrap(spacing:8,runSpacing:8,children:[_SummaryPill('Usuarios','$registered',Icons.people),_SummaryPill('Municipales','$municipal',Icons.apartment),_SummaryPill('Recolectores','$collectors',Icons.local_shipping)]),
      const SizedBox(height:8),Row(children:[Expanded(child:_Metric(label:'Reportes',value:store.loaded?'${store.reports.length}':'…',icon:Icons.assignment_outlined)),const SizedBox(width:8),Expanded(child:_Metric(label:'Activos',value:store.loaded?'$active':'…',icon:Icons.pending_actions)),const SizedBox(width:8),Expanded(child:_Metric(label:'Sin asignar',value:store.loaded?'$unassigned':'…',icon:Icons.warning_amber_outlined))]),
      const SizedBox(height:18),const Text('Funciones del administrador',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
      _InfoTile(icon:Icons.manage_accounts_outlined,title:'Usuarios, roles y distritos',subtitle:'Consulta cuentas; invita al personal, controla los roles y sus accesos.',onTap:()=>onNavigate(4)),
      _InfoTile(icon:Icons.local_shipping_outlined,title:'Brigadas y supervisión',subtitle:'Revisa la distribución de personal en cada distrito desde Usuarios.',onTap:()=>onNavigate(4)),
      _InfoTile(icon:Icons.query_stats_outlined,title:'Reportes e indicadores',subtitle:'Consulta incidencias en los ocho distritos y supervisa las pendientes.',onTap:()=>onNavigate(2)),
      _InfoTile(icon:Icons.route_outlined,title:'Rutas y horarios',subtitle:'Consulta turnos y paradas por distrito.',onTap:()=>onNavigate(3)),
      if(store.error!=null)Card(child:ListTile(leading:const Icon(Icons.wifi_off,color:Colors.deepOrange),title:const Text('Sincronización pendiente'),subtitle:Text(store.error!))),
    ]);
  }
}

class _SummaryPill extends StatelessWidget {
  final String label,value;final IconData icon;
  const _SummaryPill(this.label,this.value,this.icon);
  @override Widget build(BuildContext context)=>Chip(avatar:Icon(icon,size:19),label:Text('$label: $value'));
}

class MunicipalHome extends StatelessWidget {
  final DataStore store;final String userName,district;final ValueChanged<int> onNavigate;
  const MunicipalHome({super.key,required this.store,required this.userName,required this.district,required this.onNavigate});
  @override Widget build(BuildContext context){
    final items=store.reports.where((r)=>r.district==district).toList();
    final pending=items.where((r)=>r.status!='Solucionado').length;
    final unassigned=items.where((r)=>r.collector=='Sin asignar' && r.status!='Solucionado').length;
    return ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[Color(0xFF124B43),Color(0xFF158069)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.account_balance_outlined,color:Colors.white,size:33),SizedBox(width:10),Text('PANEL MUNICIPAL',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.bold))]),
        const SizedBox(height:12),Text('Municipalidad de $district',style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w900)),
        Text('Responsable: $userName',style:const TextStyle(color:Colors.white70)),const SizedBox(height:8),
        const Text('Gestiona únicamente los reportes, brigadas y rutas de tu distrito.',style:TextStyle(color:Colors.white)),
        const SizedBox(height:12),FilledButton.icon(onPressed:()=>onNavigate(4),icon:const Icon(Icons.assignment_turned_in_outlined),label:const Text('Gestionar incidencias')),
      ])),
      const SizedBox(height:12),Row(children:[Expanded(child:_Metric(label:'Reportes',value:store.loaded?'${items.length}':'…',icon:Icons.assignment_outlined)),const SizedBox(width:8),Expanded(child:_Metric(label:'Pendientes',value:store.loaded?'$pending':'…',icon:Icons.pending_actions)),const SizedBox(width:8),Expanded(child:_Metric(label:'Sin brigada',value:store.loaded?'$unassigned':'…',icon:Icons.person_off_outlined))]),
      const SizedBox(height:16),const Text('Funciones municipales',style:TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
      _InfoTile(icon:Icons.assignment_turned_in_outlined,title:'Atender y priorizar reportes',subtitle:'Revisa incidencias, asigna brigadas y actualiza sus estados.',onTap:()=>onNavigate(4)),
      _InfoTile(icon:Icons.alt_route,title:'Rutas del distrito',subtitle:'Consulta los turnos y paradas por sector.',onTap:()=>onNavigate(3)),
      _InfoTile(icon:Icons.map_outlined,title:'Mapa de incidencias',subtitle:'Consulta los puntos de tu distrito sobre OpenStreetMap.',onTap:()=>onNavigate(1)),
      _InfoTile(icon:Icons.list_alt_outlined,title:'Historial de reportes',subtitle:'Consulta el estado de los registros municipales.',onTap:()=>onNavigate(2)),

    ]);
  }
}

class CollectorHome extends StatelessWidget {
  final DataStore store;final String userName,brigade;final ValueChanged<int> onNavigate;
  const CollectorHome({super.key,required this.store,required this.userName,required this.brigade,required this.onNavigate});
  @override Widget build(BuildContext context){
    final items=store.reports.where((r)=>r.collector==brigade && r.status!='Solucionado').toList();
    final completed=items.where((r)=>store.collected.contains(r.id)).length;
    return ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[Color(0xFF165B45),Color(0xFF2B916A)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.local_shipping,color:Colors.white,size:35),SizedBox(width:10),Text('PANEL DEL RECOLECTOR',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.bold))]),
        const SizedBox(height:12),Text('Mi jornada de trabajo',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:27)),
        Text('Hola, ${userName.trim().isEmpty?'Recolector':userName.trim().split(' ').first}',style:const TextStyle(color:Colors.white70)),
        const SizedBox(height:6),Text('Brigada: ${brigade.isEmpty ? 'Sin asignar' : brigade}',style:const TextStyle(color:Colors.white)),
        const SizedBox(height:12),FilledButton.icon(onPressed:()=>onNavigate(4),icon:const Icon(Icons.route),label:const Text('Abrir mis puntos')),
      ])),
      const SizedBox(height:12),Row(children:[Expanded(child:_Metric(label:'Asignados',value:store.loaded?'${items.length}':'…',icon:Icons.place_outlined)),const SizedBox(width:8),Expanded(child:_Metric(label:'Marcados',value:store.loaded?'$completed':'…',icon:Icons.task_alt)),const SizedBox(width:8),Expanded(child:_Metric(label:'Restantes',value:store.loaded?'${items.length-completed}':'…',icon:Icons.pending_actions))]),
      const SizedBox(height:16),const Text('Funciones del recolector',style:TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
      _InfoTile(icon:Icons.location_on_outlined,title:'Mis puntos asignados',subtitle:'Ve las incidencias de tu brigada y márcalas como atendidas.',onTap:()=>onNavigate(4)),
      _InfoTile(icon:Icons.route_outlined,title:'Ver recorrido en el mapa',subtitle:'Consulta los horarios y paradas de tu circuito.',onTap:()=>onNavigate(4)),
      _InfoTile(icon:Icons.map_outlined,title:'Mapa general',subtitle:'Ubica las incidencias accesibles a tu perfil.',onTap:()=>onNavigate(1)),
      if(items.isEmpty)const Card(child:ListTile(leading:Icon(Icons.check_circle_outline),title:Text('No tienes incidencias pendientes asignadas'),subtitle:Text('La municipalidad asignará los reportes a tu brigada.'))),
    ]);
  }
}

// Panel administrativo conectado a Supabase Auth y RLS.
// Las invitaciones del personal se envían desde una Edge Function autorizada.
class AdminDashboard extends StatefulWidget {
  final DataStore store;
  final DemoAuth auth;
  const AdminDashboard({super.key, required this.store, required this.auth});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  static const roles = <String, String>{
    'citizen': 'Ciudadano',
    'collector': 'Recolector',
    'municipal': 'Municipalidad',
    'admin': 'Administrador',
  };
  static final brigades = [...cuscoDistricts.map((d)=>'Brigada ${d.name}')];
  String query = '';
  int section = 0;

  void notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> addUser() async {
    final name=TextEditingController(), email=TextEditingController();
    String role='municipal', district='Cusco';
    final form=GlobalKey<FormState>();
    bool sending=false;
    final invited=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(
      builder:(context,update)=>AlertDialog(
        title:const Text('Invitar personal con correo real'),
        content:SizedBox(width:430,child:Form(key:form,child:SingleChildScrollView(
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            const Text('Supabase enviará un enlace de invitación. El trabajador establecerá su contraseña; no se utilizan las claves antiguas de demostración.'),
            const SizedBox(height:12),
            TextFormField(controller:name,decoration:const InputDecoration(labelText:'Nombre completo',border:OutlineInputBorder()),
              validator:(v)=>(v==null||v.trim().length<3)?'Escribe el nombre completo':null),
            const SizedBox(height:12),
            TextFormField(controller:email,keyboardType:TextInputType.emailAddress,
              decoration:const InputDecoration(labelText:'Correo real que pueda recibir invitaciones',border:OutlineInputBorder()),
              validator:(v)=>(v==null||!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))?'Correo inválido':null),
            const SizedBox(height:12),
            DropdownButtonFormField<String>(initialValue:role,decoration:const InputDecoration(labelText:'Rol',border:OutlineInputBorder()),
              items:const [DropdownMenuItem(value:'municipal',child:Text('Municipalidad')),DropdownMenuItem(value:'collector',child:Text('Recolector'))],
              onChanged:(v)=>update(()=>role=v??role)),
            const SizedBox(height:12),
            DropdownButtonFormField<String>(initialValue:district,decoration:const InputDecoration(labelText:'Distrito',border:OutlineInputBorder()),
              items:[for(final d in cuscoDistricts) DropdownMenuItem(value:d.name,child:Text(d.name))],
              onChanged:(v)=>update(()=>district=v??district)),
          ])))),
        actions:[
          TextButton(onPressed:sending?null:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
          FilledButton(onPressed:sending?null:()async {
            if(!form.currentState!.validate())return;
            update(()=>sending=true);
            final error=await widget.auth.inviteStaff(name.text,email.text,role,district);
            if(!ctx.mounted)return;
            if(error!=null){ update(()=>sending=false);
              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(error)));
            } else { Navigator.pop(ctx,true); }
          },child:Text(sending?'Enviando...':'Enviar invitación')),
        ],
      )));
    name.dispose(); email.dispose();
    if(invited==true) notice('Invitación enviada. El trabajador debe revisar su correo.');
  }

  Future<void> createDemoAccounts() async {
    final confirmed=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
      title:const Text('Crear 16 cuentas de prueba'),
      content:const Text('Se crearán 8 cuentas municipales y 8 recolectores, con contraseñas aleatorias distintas y correos de prueba .invalid.\n\n'
        'No son usuarios oficiales ni recibirán correos. Las claves solo se mostrarán una vez. '
        'Úsalas exclusivamente para la sustentación; no para el despliegue público.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('Crear cuentas demo')),
      ],
    ));
    if(confirmed!=true||!mounted)return;
    notice('Creando cuentas en Supabase...');
    final result=await widget.auth.provisionDemoStaff();
    if(!mounted)return;
    if(result['error']!=null){notice(result['error'].toString());return;}
    final entries=(result['created'] is List)?result['created'] as List:[];
    final failures=(result['errors'] is List)?result['errors'] as List:[];
    final skipped=(result['skipped'] is List)?result['skipped'] as List:[];
    final buffer=StringBuffer('CUSCO LIMPIO — CUENTAS DE PRUEBA\n'
      'No usar en producción. Direcciones .invalid sin recuperación de contraseña.\n\n');
    for(final raw in entries){
      if(raw is! Map)continue;
      buffer.writeln('--------------------------');
      buffer.writeln('Distrito: ${raw['district']}');
      buffer.writeln('Rol: ${raw['role']}');
      buffer.writeln('Correo: ${raw['email']}');
      buffer.writeln('Contraseña: ${raw['password']}');
    }
    if(skipped.isNotEmpty){buffer.writeln('Ya existentes (contraseñas no recuperables): ${skipped.join(', ')}');}
    if(failures.isNotEmpty){buffer.writeln('Errores: ${failures.join(' | ')}');}
    final credentials=buffer.toString();
    await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
      title:Text('Cuentas creadas: ${entries.length}'),
      content:SizedBox(width:490,height:410,child:SingleChildScrollView(
        child:SelectableText(credentials))),
      actions:[
        FilledButton.icon(onPressed:()async{
          await Clipboard.setData(ClipboardData(text:credentials));
          if(dialogContext.mounted){ScaffoldMessenger.of(dialogContext).showSnackBar(
            const SnackBar(content:Text('Credenciales copiadas. Guárdalas fuera del repositorio.')));}
        },icon:const Icon(Icons.copy),label:const Text('Copiar todas')),
        TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Cerrar')),
      ],
    ));
  }

  Future<void> createSeparateAdmin() async {
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Crear administrador separado'),
      content:const Text('Se creará administrador@demo.cuscolimpio.invalid con una contraseña aleatoria. '
        'La contraseña se mostrará UNA SOLA VEZ. Guarda el acceso antes de cambiar tu cuenta a ciudadano.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Crear administrador'))],
    ));
    if(yes!=true||!mounted)return;
    final response=await widget.auth.transitionAdmin('create');
    if(!mounted)return;
    if(response['error']!=null){notice(response['error'].toString());return;}
    final credentials='CUENTA ADMINISTRADORA DE PRUEBA\n\nCorreo: ${response['email']}\nContraseña: ${response['password']}\n\n'
      'NO compartir ni incluir en repositorio. Cambiar antes del despliegue público.';
    await showDialog<void>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(
      title:const Text('Nuevo administrador: guarda las credenciales'),
      content:SizedBox(width:430,child:SelectableText(credentials)),
      actions:[FilledButton.icon(onPressed:()async{
        await Clipboard.setData(ClipboardData(text:credentials));
        if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
          content:Text('Credenciales copiadas. Guárdalas en un lugar privado.')));
      },icon:const Icon(Icons.copy),label:const Text('Copiar credenciales')),
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Ya las guardé'))],
    ));
  }

  Future<void> convertMyAccountToCitizen() async {
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Convertir mi cuenta en ciudadano'),
      content:Text('Tu cuenta ${widget.auth.current?.email??''} perderá el acceso administrativo. '
        'Antes debes haber creado el administrador separado y guardado su contraseña. '
        'Si confirmas, cerrarás sesión y volverás a entrar como Ciudadano.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirmar cambio de rol'))],
    ));
    if(yes!=true||!mounted)return;
    final result=await widget.auth.transitionAdmin('demote');
    if(!mounted)return;
    if(result['error']!=null)notice(result['error'].toString());
  }

  Future<void> editUser(DemoUser user) async {
    String role = user.role;
    String brigade = brigades.contains(user.brigade) ? user.brigade : 'Brigada ${user.district.isEmpty ? 'Cusco' : user.district}';
    String staffDistrict = cuscoDistricts.any((d)=>d.name==user.district)?user.district:'Cusco';
    final proceed = await showDialog<bool>(context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Editar ${user.name}'),
          content: SizedBox(width: 400, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(user.email),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(initialValue: role,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: [for (final entry in roles.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value))],
                onChanged: (v) => update(() => role = v ?? role)),
              if (role == 'municipal' || role == 'collector') DropdownButtonFormField<String>(
                initialValue: staffDistrict,
                decoration: const InputDecoration(labelText:'Distrito asignado'),
                items:[for (final d in cuscoDistricts)DropdownMenuItem(value:d.name,child:Text(d.name))],
                onChanged:(v)=>update((){staffDistrict=v??staffDistrict;brigade='Brigada $staffDistrict';})),
              if (role == 'collector') DropdownButtonFormField<String>(
                initialValue: brigade,
                decoration: const InputDecoration(labelText: 'Brigada'),
                items: [for (final b in brigades) DropdownMenuItem(value: b, child: Text(b))],
                onChanged: (v) => update(() => brigade = v ?? brigade)),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Guardar cambios')),
          ],
        ),
      ));
    if (proceed == true) {
      final error = await widget.auth.updateStaff(user.id, role, brigade,district:(role=='municipal'||role=='collector')?staffDistrict:user.district);
      notice(error ?? 'Cambios guardados correctamente.');
    }
  }

  Future<void> removeUser(DemoUser user) async {
    final confirm = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desactivar cuenta'),
        content: Text('¿Desactivar la cuenta de ${user.name}? Los reportes se conservarán.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ));
    if (confirm == true) {
      final error = await widget.auth.deleteUser(user.id);
      notice(error ?? 'Usuario desactivado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(animation: widget.auth, builder: (context, _) {
      final users = widget.auth.users.where((u) =>
        u.name.toLowerCase().contains(query.toLowerCase()) ||
        u.email.toLowerCase().contains(query.toLowerCase())).toList();
      final total = widget.store.reports.length;
      final solved = widget.store.reports.where((r) => r.status == 'Solucionado').length;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Container(padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: const Color(0xFFE9EFF8),
            borderRadius: BorderRadius.circular(20)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Administración del sistema',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 23, color: Color(0xFF172A46))),
            SizedBox(height: 5),
            Text('Gestiona roles y distritos con Supabase, consulta indicadores y auditoría.'),
          ])),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(label: const Text('Usuarios'), selected: section == 0,
            onSelected: (_) => setState(() => section = 0)),
          ChoiceChip(label: const Text('Brigadas'), selected: section == 1,
            onSelected: (_) => setState(() => section = 1)),
          ChoiceChip(label: const Text('Indicadores'), selected: section == 2,
            onSelected: (_) => setState(() => section = 2)),
          ChoiceChip(label: const Text('Herramientas'), selected: section == 3,
            onSelected: (_) => setState(() => section = 3)),
        ]),
        const SizedBox(height: 12),
        if (section == 0) ...[
          Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 8, children: [
            Text('Cuentas registradas: ${widget.auth.users.length}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            FilledButton.icon(onPressed: addUser,
              icon: const Icon(Icons.person_add_alt_1), label: const Text('Invitar personal')),
            const Tooltip(message:'Las 16 cuentas demo existentes ya se administran desde Supabase. No regenerar contraseñas.',
              child:Chip(label:Text('16 accesos de prueba configurados'))),
            TextButton.icon(onPressed:()=>widget.auth.refreshUsers(),
              icon:const Icon(Icons.refresh),label:const Text('Actualizar usuarios')),
          ]),
          const SizedBox(height: 8),
          TextField(onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search),
              labelText: 'Buscar por nombre o correo', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          for (final user in users) Card(child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(user.name),
              subtitle: Text('${user.email} · ${roles[user.role] ?? user.role}'
                '${user.brigade.isEmpty ? '' : ' · ${user.brigade}'}'
                '${user.district.isEmpty ? '' : ' · ${user.district}'}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Editar rol y brigada', icon: const Icon(Icons.edit_outlined),
                  onPressed: user.id==widget.auth.current?.id?null:() => editUser(user)),
                IconButton(tooltip: 'Desactivar cuenta', icon: const Icon(Icons.delete_outline),
                  onPressed: user.id==widget.auth.current?.id?null:() => removeUser(user)),
              ]),
            ),
          )),
          if (users.isEmpty) const Padding(padding: EdgeInsets.all(16),
            child: Text('No hay usuarios que coincidan con la búsqueda.')),
        ],
        if (section == 1) ...[
          const Text('Brigadas y personal asignado',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 6),
          const Text('Puedes cambiar la brigada de un recolector desde la sección Usuarios.'),
          for (final b in brigades) Card(child: ListTile(
            leading: const Icon(Icons.local_shipping_outlined),
            title: Text(b),
            subtitle: Text('Recolectores: ${widget.auth.users.where((u) => u.role == 'collector' && u.brigade == b).length}'
              ' · Reportes: ${widget.store.reports.where((r) => r.collector == b).length}'),
            onTap: () => setState(() {section = 0; query = '';}),
            trailing: const Icon(Icons.chevron_right),
          )),
        ],
        if (section == 2) ...[
          Card(child: ListTile(title: const Text('Reportes registrados'), trailing: Text('$total'))),
          Card(child: ListTile(title: const Text('Reportes solucionados'), trailing: Text('$solved'))),
          Card(child: ListTile(title: const Text('Pendientes o en atención'), trailing: Text('${total - solved}'))),
          Card(child: ListTile(title: const Text('Usuarios'), trailing: Text('${widget.auth.users.length}'))),
          const Text('Indicadores basados en los reportes disponibles en Supabase.'),
        ],
        if (section == 3) ...[
          const Card(child:ListTile(leading:Icon(Icons.verified_user_outlined),
            title:Text('Administrador principal activo'),
            subtitle:Text('La cuenta administradora se mantiene con su rol actual. No se cambia a ciudadano.'))),
          const Card(child:Padding(padding:EdgeInsets.all(14),child:Text(
            'El administrador supervisa toda la provincia, controla cuentas, roles, distritos y brigadas. '
            'La operación diaria y las asignaciones de incidencias corresponden a cada municipalidad.'))),
          OutlinedButton.icon(icon:const Icon(Icons.refresh),label:const Text('Actualizar datos de Supabase'),
            onPressed:()async {await Future.wait([widget.store.load(),widget.auth.refreshUsers()]);notice('Datos actualizados.');}),
          OutlinedButton.icon(onPressed: widget.auth.signOut,
            icon: const Icon(Icons.logout), label: const Text('Cerrar sesión')),
        ],
      ]);
    });
  }
}

class AccountView extends StatelessWidget {
  final DemoUser user;
  final DemoAuth auth;
  final DataStore store;
  const AccountView({super.key,required this.user,required this.auth,required this.store});
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const CircleAvatar(radius:40,child:Icon(Icons.person,size:42)),const SizedBox(height:14),
    Text(user.name,textAlign:TextAlign.center,style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800)),
    Text(user.email,textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54)),
    const SizedBox(height:17),Card(child:ListTile(leading:const Icon(Icons.badge_outlined),title:const Text('Perfil'),subtitle:const Text('Ciudadano'))),
    Card(child:ListTile(leading:const Icon(Icons.assignment_outlined),title:const Text('Reportes accesibles para tu cuenta'),subtitle:Text('${store.reports.length} reportes visibles según tus permisos'))),
    Card(child:ListTile(leading:const Icon(Icons.lock_outline),title:const Text('Privacidad y almacenamiento'),subtitle:const Text('Sesión Supabase Auth, fotografías privadas y acceso limitado por rol.'))),
    const SizedBox(height:17),OutlinedButton.icon(onPressed:auth.signOut,icon:const Icon(Icons.logout),label:const Text('Cerrar sesión')),
  ]);
}

class HomeView extends StatelessWidget {
  final DataStore store; final UserRole role; final String userName; final String? district; final ValueChanged<int> onNavigate;
  const HomeView({super.key,required this.store,required this.role,required this.userName,this.district,required this.onNavigate});
  @override Widget build(BuildContext context){
    final localReports = store.reports.where((r)=>district==null||r.district==district).toList();
    final pending=localReports.where((r)=>r.status!='Solucionado').length;
    return ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF082E30),Color(0xFF167B64),Color(0xFF36A979)]),borderRadius:BorderRadius.circular(24)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.eco_outlined,color:Colors.white,size:28),const SizedBox(height:8),
          Text('Hola, ${userName.trim().isEmpty ? 'bienvenido' : userName.trim().split(' ').first}',style:const TextStyle(fontWeight:FontWeight.w700,color:Colors.white,fontSize:16)),const SizedBox(height:7),
          Text(role==UserRole.municipal?'Centro de operaciones':role==UserRole.collector?'Mi jornada de recolección':'Cusco más limpio, juntos',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:Colors.white)),
          const SizedBox(height:8),Text(district == null || district!.isEmpty
            ?'Panel ${roleName(role)} · Provincia del Cusco':'Panel ${roleName(role)} · $district',
            style:const TextStyle(color:Colors.white70)),
          const SizedBox(height:10),FilledButton.icon(onPressed:()=>onNavigate(role==UserRole.collector?4:1),icon:const Icon(Icons.map),label:Text(role==UserRole.collector?'Ver puntos asignados':'Explorar mapa'))])),
      Padding(padding:const EdgeInsets.only(top:8),child:Row(children:[Icon(store.error==null?Icons.sync:Icons.warning_amber_rounded,size:15,color:store.error==null?Colors.black54:Colors.deepOrange),const SizedBox(width:6),Expanded(child:Text(store.error!=null?'Sin conexión con los datos. Comprueba Internet y vuelve a cargar.':store.lastSynced==null?'Cargando información…':'Sincronizado: ${TimeOfDay.fromDateTime(store.lastSynced!).format(context)}',style:const TextStyle(fontSize:12,color:Colors.black54)))])),
      if(!store.loaded)const Padding(padding:EdgeInsets.only(top:10),child:LinearProgressIndicator()),
      const SizedBox(height:15),Row(children:[Expanded(child:_Metric(label:'Reportes',value:store.loaded?'${localReports.length}':'…',icon:Icons.assignment_outlined)),const SizedBox(width:9),Expanded(child:_Metric(label:'Por atender',value:store.loaded?'$pending':'…',icon:Icons.pending_actions_outlined)),const SizedBox(width:9),Expanded(child:_Metric(label:'Atendidos',value:store.loaded?'${localReports.where((r)=>r.status=='Solucionado').length}':'…',icon:Icons.check_circle_outline))]),
      const SizedBox(height:12),_HistorySummary(store:store,district:district),
      const SizedBox(height:20),const Text('Accesos rápidos',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),const SizedBox(height:8),
      if(role==UserRole.citizen)_InfoTile(icon:Icons.add_a_photo_outlined,title:'Reportar con fotografía',subtitle:'Toma una foto o elige una de la galería, marca la ubicación y envía el reporte.',onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ReportForm(store:store)))),
      if(role!=UserRole.citizen)_InfoTile(icon:Icons.alt_route,title:'Rutas y horarios por brigada',subtitle:'Consulta recorridos por brigada, paradas y horarios de atención.',onTap:()=>onNavigate(3)),
      _InfoTile(icon:Icons.place_outlined,title:'Ver puntos en Cusco',subtitle:'Explora las incidencias y las zonas de recolección en el mapa.',onTap:()=>onNavigate(1)),
      if(role==UserRole.municipal)_InfoTile(icon:Icons.assignment_turned_in_outlined,title:'Gestionar reportes y brigadas',subtitle:'Asigna equipos, prioriza incidencias y actualiza sus estados.',onTap:()=>onNavigate(4)),
      if(role==UserRole.collector)_InfoTile(icon:Icons.local_shipping_outlined,title:'Seguimiento del recolector',subtitle:'Consulta puntos asignados y márcalos como atendidos.',onTap:()=>onNavigate(4)),
      const SizedBox(height:10),
    ]);
  }
}
class _Metric extends StatelessWidget {final String label,value;final IconData icon; const _Metric({required this.label,required this.value,required this.icon});
  @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Icon(icon,color:_green),const SizedBox(height:6),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold)),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:11))])));}
class _InfoTile extends StatelessWidget {final IconData icon;final String title,subtitle;final VoidCallback onTap;
  const _InfoTile({required this.icon,required this.title,required this.subtitle,required this.onTap});
  @override Widget build(BuildContext context)=>Card(child:ListTile(onTap:onTap,leading:CircleAvatar(backgroundColor:const Color(0xFFE6F3EC),child:Icon(icon,color:_green)),title:Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right)));}

Future<Position?> askLocation(BuildContext context) async {
  try {
    // El botón del mapa resuelve permisos y GPS, sin pantalla adicional.
    var permission=await Geolocator.checkPermission();
    if(permission==LocationPermission.denied){
      permission=await Geolocator.requestPermission();
    }
    if(permission==LocationPermission.denied || permission==LocationPermission.deniedForever){
      if(context.mounted){
        final open=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('Permiso de ubicación'),
          content:const Text('Para centrar el mapa en tu ubicación, autoriza el acceso desde los ajustes del teléfono. También puedes marcar un punto manualmente.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Ahora no')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Abrir permisos'))]));
        if(open==true)await Geolocator.openAppSettings();
      }
      return null;
    }
    if(!await Geolocator.isLocationServiceEnabled()){
      if(context.mounted){
        final open=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('Activar ubicación'),
          content:const Text('El servicio de ubicación del teléfono está desactivado. Actívalo para centrar el mapa automáticamente.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Después')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Abrir ajustes'))]));
        if(open==true)await Geolocator.openLocationSettings();
      }
      return null;
    }
    // Fast first fix; accurate location still available through GPS.
    final cached=await Geolocator.getLastKnownPosition();
    if(cached!=null && DateTime.now().difference(cached.timestamp).inMinutes<5){return cached;}
    return await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(
        accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:18)));
  }catch(e){if(context.mounted)_show(context,'No se pudo obtener el GPS. Puedes tocar el mapa: $e');return null;}
}

void _show(BuildContext c,String message){ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(message)));}
Color statusColor(String value)=>switch(value){'Solucionado'=>const Color(0xFF2E8A56),'En atención'=>const Color(0xFFE08A28),'Asignado'=>const Color(0xFF2583AE),'Por verificar'||'En verificación'=>const Color(0xFF7B67AC),_=>const Color(0xFFD05C50)};


class ReportsMapView extends StatefulWidget {final DataStore store;final String? district;const ReportsMapView({super.key,required this.store,this.district});@override State<ReportsMapView> createState()=>_ReportsMapViewState();}
class _ReportsMapViewState extends State<ReportsMapView> {
  final controller=MapController();
  bool pointsOnly=false,getting=false;
  LatLng? me; String? gpsStatus;
  Future<void> locate() async {
    setState(() {getting=true;gpsStatus='Consultando el GPS del teléfono...';});
    final pos=await askLocation(context);
    if(!mounted)return;
    setState(() {getting=false;if(pos!=null)me=LatLng(pos.latitude,pos.longitude);
      gpsStatus=pos==null?'No se obtuvo ubicación. Revisa permisos o servicio GPS.':
       'Ubicación detectada · precisión ${pos.accuracy.toStringAsFixed(0)} m';});
    if(pos!=null)controller.move(LatLng(pos.latitude,pos.longitude),16);
  }
  @override Widget build(BuildContext context){
    final reports=widget.store.reports.where((r)=>(widget.district==null||r.district==widget.district)&&(!pointsOnly||r.status!='Solucionado')).toList();
    return Column(children:[

      Padding(padding:const EdgeInsets.fromLTRB(14,8,14,8),child:Row(children:[const Expanded(child:Text('Mapa de incidencias',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800))),
        IconButton(tooltip:'Ver todas las incidencias',onPressed:reports.isEmpty?null:()=>controller.fitCamera(CameraFit.bounds(bounds:LatLngBounds.fromPoints([for(final r in reports)r.location]),padding:const EdgeInsets.all(36),maxZoom:16)),icon:const Icon(Icons.center_focus_weak)),
        IconButton(tooltip:'Acercar',onPressed:()=>controller.move(controller.camera.center,controller.camera.zoom+1),icon:const Icon(Icons.add)),
        IconButton(tooltip:'Alejar',onPressed:()=>controller.move(controller.camera.center,controller.camera.zoom-1),icon:const Icon(Icons.remove))])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:14),child:Row(children:[const Expanded(child:Text('Solo pendientes / en atención')),Switch(value:pointsOnly,onChanged:(v)=>setState(()=>pointsOnly=v))])),
      Expanded(child:Stack(children:[
        FlutterMap(mapController:controller,options:MapOptions(initialCenter:_center,initialZoom:13.3,initialCameraFit:reports.length>1?CameraFit.bounds(bounds:LatLngBounds.fromPoints([for(final r in reports)r.location]),padding:const EdgeInsets.all(45),maxZoom:15):null),children:[
          TileLayer(urlTemplate:_tileUrl,userAgentPackageName:'com.unsaac.cusco_limpio_flutter'),
          MarkerLayer(markers:[for(final r in reports)Marker(point:r.location,width:38,height:45,child:GestureDetector(onTap:()=>_reportDetail(context,widget.store,r),child:Tooltip(message:r.address,child:Icon(Icons.location_on,size:38,color:statusColor(r.status))))),
            if(me!=null)Marker(point:me!,width:40,height:40,child:const Icon(Icons.my_location,color:Colors.blue,size:34))]),
          const SimpleAttributionWidget(source:Text(_tileCredits)),
        ]),
        Positioned(top:10,right:10,child:FloatingActionButton.small(heroTag:'map-gps',backgroundColor:Colors.white,
          tooltip:'Ir a mi ubicación',onPressed:getting?null:locate,
          child:getting?const CircularProgressIndicator(strokeWidth:2):const Icon(Icons.my_location,color:_green))),
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:15,vertical:7),child:Wrap(spacing:10,runSpacing:6,children:[for(final s in ['Pendiente','Asignado','En atención','Por verificar','Solucionado'])Row(mainAxisSize:MainAxisSize.min,children:[CircleAvatar(radius:5,backgroundColor:statusColor(s)),const SizedBox(width:4),Text(s,style:const TextStyle(fontSize:11))])])),
    ]);
  }
}

class ReportsView extends StatefulWidget {final DataStore store;final UserRole role;final String? district;const ReportsView({super.key,required this.store,required this.role,this.district});@override State<ReportsView> createState()=>_ReportsViewState();}
class _ReportsViewState extends State<ReportsView> {
  String filter='Todos';
  @override Widget build(BuildContext context)=>AnimatedBuilder(
    animation:widget.store,
    builder:(context,child){
      final records=widget.store.reports.where((r)=>(widget.district==null||r.district==widget.district)&&(filter=='Todos'||r.status==filter)).toList()
        ..sort((a,b)=>b.createdAt.compareTo(a.createdAt));
      return Scaffold(body:Column(children:[Padding(padding:const EdgeInsets.all(14),child:Row(children:[const Expanded(child:Text('Reportes ciudadanos',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800))),if(widget.role==UserRole.citizen)FilledButton.icon(onPressed:() async {final created=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>ReportForm(store:widget.store)));if(created==true&&mounted)setState((){});},icon:const Icon(Icons.add),label:const Text('Nuevo'))])),
        SizedBox(height:46,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:[for(final s in ['Todos','Pendiente','Asignado','En atención','Por verificar','Solucionado','Rechazado'])Padding(padding:const EdgeInsets.only(right:6),child:ChoiceChip(label:Text(s),selected:filter==s,onSelected:(_)=>setState(()=>filter=s)))])),
        Expanded(child:records.isEmpty?const Center(child:Text('No hay reportes para este filtro.')):ListView.builder(padding:const EdgeInsets.all(12),itemCount:records.length,itemBuilder:(_,i)=>ReportCard(report:records[i],onTap:()=>_reportDetail(context,widget.store,records[i]))))]));
    });
}
class ReportCard extends StatelessWidget {
  final CleanReport report;
  final VoidCallback onTap;
  const ReportCard({super.key,required this.report,required this.onTap});
  @override Widget build(BuildContext context)=>Card(
    child:InkWell(borderRadius:BorderRadius.circular(18),onTap:onTap,
      child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
        ClipRRect(borderRadius:BorderRadius.circular(12),child:reportPhoto(report.photo,width:91,height:101)),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(displayReportTitle(report),maxLines:2,overflow:TextOverflow.ellipsis,
            style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
          const SizedBox(height:3),
          Text(report.address,maxLines:2,overflow:TextOverflow.ellipsis),
          const SizedBox(height:4),
          Text('${report.district} · ${dateLabel(report.createdAt)} · N.º ${report.id.substring(0,report.id.length<8?report.id.length:8)}',
            style:const TextStyle(fontSize:11,color:Colors.black54)),
          const SizedBox(height:5),
          Text(report.status,style:TextStyle(color:statusColor(report.status),fontWeight:FontWeight.bold)),
        ])),
        const Icon(Icons.chevron_right),
      ]))));
}
Future<void> _reportDetail(BuildContext context,DataStore store,CleanReport r) async {
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,builder:(_)=>SafeArea(
    child:Padding(padding:const EdgeInsets.fromLTRB(20,0,20,24),child:SingleChildScrollView(child:Column(
      mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(displayReportTitle(r),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
        Text('N.º ${r.id.substring(0,r.id.length<8?r.id.length:8).toUpperCase()} · ${r.status}',style:const TextStyle(fontSize:12,color:Colors.black54)),
        const SizedBox(height:10),Text(displayReportAddress(r),style:const TextStyle(fontWeight:FontWeight.w700)),
        Text('${r.district} · ${r.type} · ${dateLabel(r.createdAt)}'),const SizedBox(height:10),
        Text(r.description),const SizedBox(height:8),
        Text('Prioridad: ${r.priority} · Brigada: ${r.collector}'),
        Text('Coordenadas: ${r.lat}, ${r.lng}'),
        if(r.isDemo)const Text('CASO DE PRUEBA: ubicación aproximada, no es una denuncia real.',
          style:TextStyle(color:Colors.deepOrange,fontWeight:FontWeight.w600)),
        const SizedBox(height:12),
        ClipRRect(borderRadius:BorderRadius.circular(12),child:reportPhoto(r.photo,height:155,width:double.infinity)),
        const SizedBox(height:6),
        Text((r.photo.startsWith('file:')||r.photo.startsWith('data:')||r.photo.startsWith('https://'))
          ?'Fotografía adjunta del reporte.':'Imagen ilustrativa; no es evidencia de este caso.',
          style:const TextStyle(fontSize:11,color:Colors.black54)),
        const SizedBox(height:16),
        const Text('Evidencia de atención del recolector',
          style:TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
        const SizedBox(height:6),
        FutureBuilder<CollectionEvidence?>(
          future:store.evidenceFor(r.id),
          builder:(context,snapshot){
            if(snapshot.connectionState!=ConnectionState.done){
              return const LinearProgressIndicator();
            }
            if(snapshot.hasError)return Text('No se pudo consultar la evidencia: ${snapshot.error}');
            final proof=snapshot.data;
            if(proof==null || proof.imageUrl==null){
              return const Card(child:ListTile(leading:Icon(Icons.photo_camera_back_outlined),
                title:Text('Falta fotografía de la atención'),
                subtitle:Text('El recolector debe cargar una foto antes de que el municipio pueda cerrar el reporte.')));
            }
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              ClipRRect(borderRadius:BorderRadius.circular(12),
                child:reportPhoto(proof.imageUrl!,height:190,width:double.infinity)),
              if(proof.note.isNotEmpty)Padding(padding:const EdgeInsets.only(top:7),
                child:Text('Trabajo informado: ${proof.note}')),
              if(proof.visitedAt!=null)Text('Evidencia registrada: ${dateLabel(proof.visitedAt!)}',
                style:const TextStyle(fontSize:12,color:Colors.black54)),
            ]);
          }),
        const SizedBox(height:14),const Text('Historial de atención',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
        FutureBuilder(
          future:Supabase.instance.client.from('report_events')
            .select('event_type,note,created_at').eq('report_id',r.id).order('created_at',ascending:true),
          builder:(context,snapshot){
            if(snapshot.connectionState!=ConnectionState.done)return const Padding(
              padding:EdgeInsets.all(12),child:LinearProgressIndicator());
            if(snapshot.hasError)return Text('No se pudo obtener el historial: ${snapshot.error}');
            final rows=snapshot.data??[];
            if(rows.isEmpty)return const Text('Aún no hay movimientos registrados.');
            return Column(children:[for(final item in rows)ListTile(
              dense:true,leading:const Icon(Icons.history_toggle_off,size:20),
              title:Text((item['event_type']??'Cambio').toString()),
              subtitle:Text((item['note']??'').toString()),
              trailing:Text((item['created_at']??'').toString().split('T').first,
                style:const TextStyle(fontSize:11)))]);
          }),
      ])))));
}

class ReportForm extends StatefulWidget {final DataStore store;const ReportForm({super.key,required this.store});@override State<ReportForm> createState()=>_ReportFormState();}
class _ReportFormState extends State<ReportForm> {
  final form=GlobalKey<FormState>();
  final desc=TextEditingController(),address=TextEditingController();
  final picker=ImagePicker();
  String district='Cusco',type='Domésticos';
  LatLng? picked;
  XFile? captured;
  final map=MapController();
  bool busy=false,gettingGps=false;
  String gpsStatus='Marca el lugar en el mapa o solicita tu ubicación.';
  String? nearestStreet;
  int _locationQuery=0;
  Timer? _reverseDebounce;

  @override void dispose(){_reverseDebounce?.cancel();desc.dispose();address.dispose();map.dispose();super.dispose();}

  void selectPoint(LatLng point,{bool fromGps=false}) {
    final query=++_locationQuery;
    _reverseDebounce?.cancel();
    setState((){
      picked=point;
      nearestStreet='Buscando calle cercana…';
      gpsStatus=fromGps?'Ubicación GPS obtenida':'Punto seleccionado; puedes ajustar el marcador.';
    });
    final previousText=address.text;
    if(previousText.trim().isEmpty || previousText.startsWith('Punto en el mapa')){
      address.text='Referencia en (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})';
    }
    _reverseDebounce=Timer(const Duration(milliseconds:650),(){
      unawaited(reverseLookupAddress(point.latitude,point.longitude).then((street){
        if(!mounted || query!=_locationQuery)return;
        setState(()=>nearestStreet=street==null?'Calle no identificada: confirma la referencia manualmente.':street);
        if(street!=null && (address.text.startsWith('Referencia en (') || address.text.trim().isEmpty)){
          address.text=street;
        }
      }));
    });
  }

  Future<void> position() async {
    if(gettingGps)return;
    setState((){gettingGps=true;gpsStatus='Consultando ubicación...';});
    final pos=await askLocation(context);
    if(!mounted)return;
    if(pos==null){
      setState((){gettingGps=false;gpsStatus='No se pudo obtener ubicación. Marca el punto manualmente.';});
      return;
    }
    setState(()=>gettingGps=false);
    final point=LatLng(pos.latitude,pos.longitude);
    selectPoint(point,fromGps:true);
    map.move(point,16.5);
  }

  Future<void> chooseImage(ImageSource source) async {
    try {
      final photo=await picker.pickImage(source:source,imageQuality:82,maxWidth:1600);
      if(photo!=null && mounted)setState(()=>captured=photo);
    } catch(e) {
      if(mounted)_show(context,'No se pudo abrir la cámara o galería: $e');
    }
  }

  Future<void> submit() async {
    if(!form.currentState!.validate())return;
    if(picked==null){_show(context,'Selecciona la ubicación del reporte.');return;}
    if(captured==null){_show(context,'Adjunta una fotografía tomada con la cámara o galería.');return;}
    setState(()=>busy=true);
    try {
      // Copia fuera de la carpeta temporal de image_picker para mantenerla en el teléfono.
      String savedPhoto;
      if (kIsWeb) {
        savedPhoto='data:${base64Encode(await captured!.readAsBytes())}';
      } else {
        final directory=await getApplicationDocumentsDirectory();
        final photoDir=Directory('${directory.path}/fotos_reportes');
        await photoDir.create(recursive:true);
        final file=await File(captured!.path).copy('${photoDir.path}/reporte_${DateTime.now().microsecondsSinceEpoch}.jpg');
        savedPhoto='file:${file.path}';
      }
      final r=CleanReport(id:'CUS-${DateTime.now().millisecondsSinceEpoch}',
        district:district,address:address.text.trim(),title:makeReportTitle(type,address.text),description:desc.text.trim(),
        type:type,photo:savedPhoto,status:'Pendiente',priority:'Media',
        collector:'Sin asignar',lat:picked!.latitude,lng:picked!.longitude,createdAt:DateTime.now());
      await widget.store.add(r);
      if(mounted){Navigator.pop(context,true);}
    } catch(e){if(mounted)_show(context,'No se pudo guardar el reporte: $e');}
    finally {if(mounted)setState(()=>busy=false);}
  }

  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Nuevo reporte con foto')),
    body:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('1. Fotografía del problema',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
      const Text('Registra lo que está ocurriendo: residuos, escombros o contenedores llenos.'),
      const SizedBox(height:12),
      if(captured!=null)ClipRRect(borderRadius:BorderRadius.circular(14),
        child:FutureBuilder<Uint8List>(future:captured!.readAsBytes(),builder:(context,snapshot)=>snapshot.hasData?Image.memory(snapshot.data!,height:185,fit:BoxFit.cover):const SizedBox(height:185,child:Center(child:CircularProgressIndicator()))))
      else Container(height:125,alignment:Alignment.center,
        decoration:BoxDecoration(color:const Color(0xFFE6F2EE),borderRadius:BorderRadius.circular(14)),
        child:const Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          Icon(Icons.add_a_photo_outlined,size:42,color:_green),Text('Todavía no hay fotografía')])) ,
      const SizedBox(height:10),
      Wrap(spacing:8,runSpacing:8,children:[
        FilledButton.icon(onPressed:()=>chooseImage(ImageSource.camera),
          icon:const Icon(Icons.camera_alt_outlined),label:const Text('Tomar foto')),
        OutlinedButton.icon(onPressed:()=>chooseImage(ImageSource.gallery),
          icon:const Icon(Icons.photo_library_outlined),label:const Text('Elegir de galería')),
      ]),
      const SizedBox(height:22),
      const Text('2. Ubicación del reporte',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
      const Text('Busca una dirección o toca el mapa. El botón de ubicación solicitará permisos automáticamente.'),

      const SizedBox(height:12),
      DropdownButtonFormField<String>(initialValue:district,
        decoration:const InputDecoration(labelText:'Distrito',border:OutlineInputBorder()),
        items:cuscoDistricts.map((d)=>d.name).toList()
          .map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
        onChanged:(v){if(v==null)return;setState(()=>district=v);final selected=districtByName(v);if(selected!=null)map.move(LatLng(selected.lat,selected.lng),14.5);}),
      const SizedBox(height:12),
      AddressSearchField(controller:address,district:district,onSelect:(result){
        final point=LatLng(result.latitude,result.longitude);
        selectPoint(point);
        map.move(point,16.5);
      }),
      SizedBox(height:320,child:ClipRRect(borderRadius:BorderRadius.circular(18),child:Stack(children:[
        FlutterMap(mapController:map,options:MapOptions(initialCenter:_center,initialZoom:14,
          onTap:(_,point){selectPoint(point);}),children:[
          TileLayer(urlTemplate:_tileUrl,userAgentPackageName:'com.unsaac.cusco_limpio_flutter'),
          if(picked!=null)MarkerLayer(markers:[Marker(point:picked!,
            width:48,height:48,child:const Icon(Icons.location_on,color:_green,size:46))]),
          const SimpleAttributionWidget(source:Text(_tileCredits)),
        ]),
        Positioned(right:12,bottom:16,child:Column(mainAxisSize:MainAxisSize.min,children:[
          FloatingActionButton.small(heroTag:'report-gps',backgroundColor:Colors.white,
            tooltip:'Usar mi ubicación',onPressed:gettingGps?null:position,
            child:gettingGps?const CircularProgressIndicator(strokeWidth:2):const Icon(Icons.my_location,color:_green)),
          const SizedBox(height:9),
          FloatingActionButton.small(heroTag:'report-zoom',backgroundColor:Colors.white,
            tooltip:'Acercar',onPressed:()=>map.move(map.camera.center,map.camera.zoom+1),
            child:const Icon(Icons.add,color:_dark)),
        ])),
        Positioned(left:12,top:12,right:70,child:IgnorePointer(child:Align(alignment:Alignment.centerLeft,
          child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),
          decoration:BoxDecoration(color:Colors.white.withValues(alpha:.93),borderRadius:BorderRadius.circular(12)),
          child:const Text('Toca el mapa para fijar el punto',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600)))))),
      ]))),
      const SizedBox(height:9),
      if(picked!=null && nearestStreet!=null)Container(
        padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
        decoration:BoxDecoration(color:const Color(0xFFE9F4ED),borderRadius:BorderRadius.circular(12)),
        child:Row(children:[const Icon(Icons.route,color:_green,size:19),const SizedBox(width:8),
          Expanded(child:Text('Calle o referencia cercana: $nearestStreet',style:const TextStyle(fontSize:12))),
          if(nearestStreet!=null && !nearestStreet!.startsWith('Buscando') && !nearestStreet!.startsWith('Calle no'))
            IconButton(tooltip:'Usar como referencia',onPressed:()=>address.text=nearestStreet!,icon:const Icon(Icons.check_circle_outline,color:_green)),
        ])),
      const SizedBox(height:9),
      Text(picked==null?'Ubicación pendiente':
        'Punto seleccionado · ${picked!.latitude.toStringAsFixed(5)}, ${picked!.longitude.toStringAsFixed(5)}'),
      const SizedBox(height:18),
      const Text('3. Información del problema',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
      const Text('Puedes corregir la referencia en el buscador de arriba. Revisa el marcador antes de guardar.',style:TextStyle(fontSize:12,color:Colors.black54)),
      const SizedBox(height:12),
      DropdownButtonFormField<String>(initialValue:type,
        decoration:const InputDecoration(labelText:'Tipo de residuo',border:OutlineInputBorder()),
        items:['Domésticos','Plásticos','Orgánicos','Escombros','Otros']
          .map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
        onChanged:(v)=>setState(()=>type=v!)),
      const SizedBox(height:12),
      TextFormField(controller:desc,maxLines:3,decoration:const InputDecoration(
        labelText:'Descripción',border:OutlineInputBorder()),
        validator:(v)=>(v?.trim().length??0)<10?'Describe el problema con al menos 10 caracteres':null),
      const SizedBox(height:18),
      FilledButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.send_outlined),
        label:Text(busy?'Guardando...':'Registrar reporte')),
      const SizedBox(height:8),
      const Text('Los reportes se guardan en Supabase; las fotografías se almacenan de forma privada.',style:TextStyle(fontSize:12,color:Colors.black54)),
    ])));
}

// Flujo municipal: ciudadano -> revisión -> asignación -> recolector -> verificación.
// Cada incidencia tiene una sola acción principal y los detalles se abren aparte.
class ManagementView extends StatefulWidget {
  final DataStore store;
  final DistrictRouteStore routesStore;
  final UserRole role;
  final String? district;
  const ManagementView({super.key,required this.store,required this.role,required this.routesStore,this.district});
  @override State<ManagementView> createState()=>_ManagementViewState();
}

class _ManagementViewState extends State<ManagementView> {
  String filter='Todos';
  String query='';
  bool working=false;
  final search=TextEditingController();

  @override void initState(){
    super.initState();
    search.addListener(_changed);
  }
  void _changed(){if(mounted)setState(()=>query=search.text.trim().toLowerCase());}
  @override void dispose(){search.removeListener(_changed);search.dispose();super.dispose();}
  void notify(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}

  Future<void> perform(Future<void> Function() action,String confirmation) async {
    if(working)return;
    setState(()=>working=true);
    try{
      await action();
      if(!mounted)return;
      notify(confirmation);
    }catch(e){
      if(mounted)notify('No se pudo guardar el cambio: $e');
    }finally{
      if(mounted)setState(()=>working=false);
    }
  }

  Future<void> assign(CleanReport r) async {
    final names=widget.store.brigadesByDistrict[r.district]??<String>[];
    final brigadeNames=names.isNotEmpty?names:<String>['Brigada ${r.district}'];
    final suggested=suggestClosestRoute(point:r.location,district:r.district,routes:widget.routesStore.forDistrict(r.district));
    final suggestedBrigade=(suggested!=null && suggested.isNear && suggested.hasAssignedBrigade && brigadeNames.contains(suggested.route.brigadeName))?suggested.route.brigadeName:null;
    final selected=await showModalBottomSheet<String>(context:context,showDragHandle:true,builder:(ctx)=>
      SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(16,8,16,22),child:Column(
        mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Asignar incidencia a una brigada',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
        const SizedBox(height:5),
        Text('${displayReportTitle(r)} · ${r.district}',maxLines:2,overflow:TextOverflow.ellipsis),
        const SizedBox(height:10),
        Container(padding:const EdgeInsets.all(11),decoration:BoxDecoration(
          color:const Color(0xFFE8F3ED),borderRadius:BorderRadius.circular(12)),
          child:Row(children:[const Icon(Icons.route,color:_green),const SizedBox(width:8),
            Expanded(child:Text(routeMatchExplanation(suggested),style:const TextStyle(fontSize:12)))])),
        const SizedBox(height:7),
        const Text('Selecciona la brigada responsable.',style:TextStyle(fontSize:11)),
        const SizedBox(height:10),
        for(final name in brigadeNames)Card(child:ListTile(
          leading:const CircleAvatar(child:Icon(Icons.local_shipping_outlined)),
          title:Text(name),subtitle:Text(name==suggestedBrigade?'Sugerida por proximidad a circuito habitual':'Equipo responsable de este distrito'),
          trailing:const Icon(Icons.chevron_right),
          onTap:()=>Navigator.pop(ctx,name))),
        const SizedBox(height:8),
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),
      ]))));
    if(selected!=null){await perform(()=>widget.store.assign(r,selected),'Reporte asignado a $selected. El recolector podrá verlo en Mis puntos.');}
  }

  Future<void> verifyAndClose(CleanReport r) async {
    await _reportDetail(context,widget.store,r);
    if(!mounted)return;
    try{
      final proof=await widget.store.evidenceFor(r.id);
      final evidenceUrl=proof?.imageUrl;
      if(evidenceUrl==null || evidenceUrl.isEmpty){
        notify('Este caso todavía no tiene una fotografía visible del recolector. Solicita evidencia antes de cerrarlo.');
        return;
      }
    }catch(e){notify('No se pudo comprobar la evidencia: $e');return;}
    if(!mounted)return;
    // La ficha contiene foto inicial y evidencia; el cierre necesita confirmación.
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('¿Verificaste la atención?'),
      content:Text('La brigada indicó que atendió ${r.address}. Comprueba la ubicación y el historial antes de confirmar el cierre.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Aún no')),
        FilledButton.icon(onPressed:()=>Navigator.pop(ctx,true),icon:const Icon(Icons.verified_outlined),label:const Text('Cerrar como solucionado'))]));
    if(confirmed==true){await perform(()=>widget.store.status(r,'Solucionado'),'Reporte verificado y cerrado.');}
  }
  Future<void> reject(CleanReport r) async {
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Descartar incidencia'),
      content:Text('¿Confirmas que esta incidencia en ${r.address} no corresponde o no procede? La operación quedará registrada.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Descartar'))]));
    if(confirmed==true){await perform(()=>widget.store.status(r,'Rechazado'),'Incidencia descartada.');}
  }
  int order(CleanReport r)=>switch(r.status){
    'Pendiente'=>0,'Por verificar'=>1,'Asignado'=>2,'En atención'=>3,'Solucionado'=>4,'Rechazado'=>5,_=>6};
  Widget _metric(String title,int count,IconData icon){
    return Expanded(child:Container(padding:const EdgeInsets.symmetric(vertical:12,horizontal:6),
      decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE0EAE4))),
      child:Column(children:[Icon(icon,color:_green,size:20),const SizedBox(height:4),Text('$count',style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800)),
        Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:11))])));
  }
  Widget _item(CleanReport r){
    final suggested=suggestClosestRoute(point:r.location,district:r.district,routes:widget.routesStore.forDistrict(r.district));
    final isClosed=r.status=='Solucionado'||r.status=='Rechazado';
    final canOperate=widget.role==UserRole.municipal && !working;
    final statusTint=statusColor(r.status);
    return Card(margin:const EdgeInsets.only(bottom:12),clipBehavior:Clip.antiAlias,child:Padding(
      padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          ClipRRect(borderRadius:BorderRadius.circular(12),child:SizedBox(width:104,height:106,
            child:reportPhoto(r.photo,width:104,height:106))),
          const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(displayReportTitle(r),maxLines:2,overflow:TextOverflow.ellipsis,
              style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),
            const SizedBox(height:4),
            Text(displayReportAddress(r),maxLines:2,overflow:TextOverflow.ellipsis,
              style:const TextStyle(fontSize:13,color:Colors.black87)),
            const SizedBox(height:6),
            Text('${r.district} · ${dateLabel(r.createdAt)}',style:const TextStyle(fontSize:11,color:Colors.black54)),
            Text('N.º ${r.id.substring(0,r.id.length<8?r.id.length:8).toUpperCase()}',
              style:const TextStyle(fontSize:11,color:Colors.black54)),
          ])),
        ]),
        const SizedBox(height:9),
        Wrap(spacing:7,runSpacing:6,children:[
          Chip(visualDensity:VisualDensity.compact,label:Text(r.status,style:TextStyle(color:statusTint,fontWeight:FontWeight.bold,fontSize:12)),
            side:BorderSide(color:statusTint.withValues(alpha:0.35))),
          Chip(visualDensity:VisualDensity.compact,label:Text('Prioridad ${r.priority}',style:const TextStyle(fontSize:12))),
          if(r.isDemo)const Chip(visualDensity:VisualDensity.compact,label:Text('Caso de prueba',style:TextStyle(fontSize:11))),
        ]),
        Text(r.description,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13)),
        const SizedBox(height:6),
        Row(children:[const Icon(Icons.groups_2_outlined,size:17,color:_green),const SizedBox(width:5),
          Expanded(child:Text(r.collector=='Sin asignar'?'Sin brigada asignada':r.collector,
            style:const TextStyle(fontWeight:FontWeight.w600,fontSize:13)))]),
        if(r.status=='Por verificar')Padding(padding:const EdgeInsets.only(top:7),
          child:Row(children:[
            Icon((widget.store.proofPaths[r.id]??'').isEmpty
              ?Icons.no_photography_outlined:Icons.verified_outlined,
              size:17,color:(widget.store.proofPaths[r.id]??'').isEmpty?Colors.deepOrange:_green),
            const SizedBox(width:6),
            Expanded(child:Text((widget.store.proofPaths[r.id]??'').isEmpty
              ?'Falta evidencia fotográfica del recolector'
              :'Fotografía de atención recibida; pendiente de revisión',
              style:const TextStyle(fontSize:12))),
          ])),
        if(!isClosed)Padding(padding:const EdgeInsets.only(top:8),child:Container(
          padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),
          decoration:BoxDecoration(color:const Color(0xFFECF5F0),borderRadius:BorderRadius.circular(10)),
          child:Row(children:[const Icon(Icons.alt_route,color:_green,size:18),const SizedBox(width:7),
            Expanded(child:Text(routeMatchExplanation(suggested),style:const TextStyle(fontSize:11)))]))),
        const SizedBox(height:9),
        Row(children:[
          Expanded(child:OutLinedButtonForDetail(r:r,onPressed:()=>_reportDetail(context,widget.store,r))),
          const SizedBox(width:7),
          if(!isClosed && canOperate)Expanded(child:switch(r.status){
            'Pendiente'=>FilledButton.icon(onPressed:()=>assign(r),icon:const Icon(Icons.groups_outlined,size:17),label:const Text('Asignar')),
            'Asignado'=>const OutlinedButton(onPressed:null,child:Text('En brigada')),
            'En atención'=>const OutlinedButton(onPressed:null,child:Text('Recolector en ruta')),
            'Por verificar'=>FilledButton.icon(onPressed:()=>verifyAndClose(r),icon:const Icon(Icons.verified,size:17),label:const Text('Verificar')),
            _=>const SizedBox.shrink(),
          }),
        ]),
        if(r.status=='Pendiente' && canOperate)
          Align(alignment:Alignment.centerRight,child:TextButton.icon(
            onPressed:()=>reject(r),icon:const Icon(Icons.block,size:17),label:const Text('Descartar reporte'))),
        if(r.status=='Por verificar' && canOperate)
          Align(alignment:Alignment.centerRight,child:TextButton.icon(
            onPressed:()=>perform(()=>widget.store.status(r,'En atención'),
              'Se solicitó corregir la atención. El recolector podrá enviar otra fotografía.'),
            icon:const Icon(Icons.replay_outlined,size:17),label:const Text('Solicitar nueva evidencia'))),
      ])));
  }
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:widget.store,builder:(context,_){
    final district=widget.district;
    final all=widget.store.reports.where((r)=>district==null||r.district==district).toList();
    all.sort((a,b){final diff=order(a).compareTo(order(b));return diff!=0?diff:b.createdAt.compareTo(a.createdAt);});
    final entries=all.where((r)=>(filter=='Todos'||r.status==filter)&&
      (query.isEmpty||'${displayReportTitle(r)} ${r.address} ${r.description} ${r.id}'.toLowerCase().contains(query))).toList();
    return ListView(padding:const EdgeInsets.all(14),children:[
      Text('Gestión de incidencias · ${district??'Provincia'}',style:const TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
      const SizedBox(height:4),
      const Text('Revisa el aviso ciudadano, asigna una brigada y verifica la atención cuando el recolector termine.',
        style:TextStyle(fontSize:12,color:Colors.black54)),
      const SizedBox(height:12),
      Row(children:[
        _metric('Sin brigada',all.where((r)=>r.collector=='Sin asignar'&&r.status=='Pendiente').length,Icons.assignment_late_outlined),
        const SizedBox(width:8),_metric('En atención',all.where((r)=>r.status=='Asignado'||r.status=='En atención').length,Icons.local_shipping_outlined),
        const SizedBox(width:8),_metric('Por verificar',all.where((r)=>r.status=='Por verificar').length,Icons.fact_check_outlined),
      ]),
      const SizedBox(height:12),
      TextField(controller:search,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Buscar calle, incidencia o número',
        border:OutlineInputBorder(),isDense:true)),
      const SizedBox(height:10),
      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        for(final s in ['Todos','Pendiente','Asignado','En atención','Por verificar','Solucionado','Rechazado'])
          Padding(padding:const EdgeInsets.only(right:6),child:ChoiceChip(label:Text(s),selected:filter==s,
            onSelected:(_)=>setState(()=>filter=s))),
      ])),
      const SizedBox(height:10),
      Text('${entries.length} reportes encontrados',style:const TextStyle(fontWeight:FontWeight.w600,fontSize:12,color:Colors.black54)),
      const SizedBox(height:8),
      for(final r in entries)_item(r),
      if(entries.isEmpty)Padding(padding:const EdgeInsets.all(24),child:Column(children:[
        const Icon(Icons.inbox_outlined,size:42,color:Colors.black38),
        const Text('No hay reportes en esta selección.'),
        const SizedBox(height:9),OutlinedButton.icon(onPressed:widget.store.load,icon:const Icon(Icons.refresh),label:const Text('Actualizar'))])),
      const SizedBox(height:12),
      const Text('Las incidencias de prueba están identificadas. La municipalidad debe verificar las evidencias antes de dar por cerrado un caso.',
        style:TextStyle(color:Colors.black54,fontSize:11)),
    ]);
  });
}

class OutLinedButtonForDetail extends StatelessWidget{
  final CleanReport r;final VoidCallback onPressed;
  const OutLinedButtonForDetail({super.key,required this.r,required this.onPressed});
  @override Widget build(BuildContext context)=>OutlinedButton.icon(
    onPressed:onPressed,icon:const Icon(Icons.visibility_outlined,size:17),label:const Text('Detalle'));
}


LatLng routeCenter(List<LatLng> points) {
  if(points.isEmpty) return _center;
  final lat = points.map((p)=>p.latitude).reduce((a,b)=>a+b)/points.length;
  final lng = points.map((p)=>p.longitude).reduce((a,b)=>a+b)/points.length;
  return LatLng(lat,lng);
}

class CollectorView extends StatefulWidget {
  final DataStore store;
  final String brigade;
  final DistrictRouteStore routesStore;
  const CollectorView({super.key,required this.store,required this.brigade,required this.routesStore});
  @override State<CollectorView> createState()=>_CollectorViewState();
}

class _CollectorViewState extends State<CollectorView> {
  final controller=MapController();
  bool locating=false,starting=false,showRoute=false,routineMode=false;
  bool _mapReady=false;
  String? _lastFitKey,selectedRoutineId;
  LatLng? me;

  void _fitVisible(List<LatLng> points,String key){
    if(!_mapReady||_lastFitKey==key)return;
    _lastFitKey=key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if(!mounted||_lastFitKey!=key)return;
      try{
        if(points.length==1){controller.move(points.first,16);}
        else if(points.length>1){controller.fitCamera(CameraFit.bounds(
          bounds:LatLngBounds.fromPoints(points),padding:const EdgeInsets.all(48),maxZoom:16));}
      }catch(e){debugPrint('No se pudo encuadrar puntos: $e');}
    });
  }


  List<CleanReport> get assigned=>widget.store.reports
    .where((r)=>r.collector==widget.brigade &&
      r.status!='Solucionado' && r.status!='Rechazado').toList()
    ..sort((a,b)=>a.status=='Por verificar'&&b.status!='Por verificar'?1:
      b.status=='Por verificar'&&a.status!='Por verificar'?-1:
      b.createdAt.compareTo(a.createdAt));

  @override void dispose(){controller.dispose();super.dispose();}

  Future<void> locate() async {
    setState(()=>locating=true);
    final position=await askLocation(context);
    if(!mounted)return;
    setState((){locating=false;if(position!=null)me=LatLng(position.latitude,position.longitude);});
    if(me!=null)controller.move(me!,15.5);
  }

  Future<void> start(CleanReport report) async {
    if(starting)return;
    setState(()=>starting=true);
    try{
      await widget.store.startCollection(report);
      if(mounted)_show(context,'Trabajo iniciado. Al finalizar, adjunta una fotografía de la atención.');
    }catch(e){if(mounted)_show(context,'No se pudo iniciar: $e');}
    finally{if(mounted)setState(()=>starting=false);}
  }

  Future<void> showProofDialog(CleanReport report) async {
    final uploaded=await showDialog<bool>(context:context,barrierDismissible:false,
      builder:(_)=>_CollectionProofDialog(store:widget.store,report:report));
    if(uploaded==true && mounted){
      _show(context,'Evidencia recibida. La municipalidad debe verificar el trabajo.');
    }
  }

  @override Widget build(BuildContext context)=>AnimatedBuilder(
    animation:Listenable.merge([widget.store,widget.routesStore]),
    builder:(context,child){
      final points=assigned;
      final pending=points.where((r)=>r.status=='Asignado'||r.status=='En atención').length;
      final checking=points.where((r)=>r.status=='Por verificar').length;
      final assignedTrip=<LatLng>[for(final r in points)r.location];
      final district=widget.brigade.startsWith('Brigada ')
        ?widget.brigade.substring(8):'Cusco';
      // El recolector solo ve como rutas habituales las que su municipio
      // asignó expresamente a su propia brigada.
      final habitual=widget.routesStore.forDistrict(district)
        .where((r)=>!widget.routesStore.isSample(r)&&r.brigadeName==widget.brigade)
        .toList();
      final selectedRoute=habitual.where((r)=>r.id==selectedRoutineId).firstOrNull ??
        (habitual.isEmpty?null:habitual.first);
      final references=selectedRoute?.points??const <LatLng>[];
      return StreetBuilder(
        input:routineMode?references:showRoute?assignedTrip:const <LatLng>[],
        builder:(road,roadStatus){
      final displayStops=road?.stops??references;
      final nearRoutine=selectedRoute==null?<CleanReport>[]:points.where((r){
        final matching=suggestClosestRoute(point:r.location,district:r.district,
          routes:widget.routesStore.forDistrict(r.district));
        return matching!=null&&matching.isNear&&matching.route.id==selectedRoute.id;
      }).toList();
      // Las incidencias se superponen como paradas adicionales a la ruta
      // cotidiana; no alteramos el orden ni las geometrías de las 26 rutas.
      final trip=routineMode?<LatLng>[...(road?.line??references),...nearRoutine.map((r)=>r.location)]
        :<LatLng>[...assignedTrip,if(road!=null)...road.line];
      final signature='${routineMode}-${selectedRoute?.id}-${road?.line.length}-'
        '${RoadRouting.key(routineMode?references:assignedTrip)}-${nearRoutine.length}';
      _fitVisible(trip,signature);
      final fallback=districtByName(district);
      final center=trip.isEmpty
        ?LatLng(fallback?.lat??_center.latitude,fallback?.lng??_center.longitude)
        :routeCenter(trip);
      return ListView(padding:const EdgeInsets.all(14),children:[
        const Text('Mis puntos de recolección',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
        const SizedBox(height:6),
        Card(child:ListTile(
          leading:const Icon(Icons.local_shipping_outlined,color:_green),
          title:Text(widget.brigade.isEmpty?'Sin brigada asignada':widget.brigade),
          subtitle:const Text('Tareas recibidas de la municipalidad'))),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child:_Metric(label:'Asignados',value:'${points.length}',icon:Icons.place_outlined)),
          const SizedBox(width:8),
          Expanded(child:_Metric(label:'Por atender',value:'$pending',icon:Icons.pending_actions_outlined)),
          const SizedBox(width:8),
          Expanded(child:_Metric(label:'En revisión',value:'$checking',icon:Icons.fact_check_outlined)),
        ]),
        const SizedBox(height:14),
        Wrap(spacing:8,runSpacing:8,children:[
          ChoiceChip(label:const Text('Incidencias asignadas'),selected:!routineMode,
            avatar:const Icon(Icons.report_outlined,size:18),
            onSelected:(_)=>setState((){routineMode=false;_lastFitKey=null;})),
          ChoiceChip(label:const Text('Ruta de recolección habitual'),selected:routineMode,
            avatar:const Icon(Icons.calendar_month_outlined,size:18),
            onSelected:(_)=>setState((){routineMode=true;_lastFitKey=null;})),
        ]),
        if(routineMode)Padding(padding:const EdgeInsets.only(top:10),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(habitual.isEmpty)const Text('Aún no se cargaron circuitos habituales del distrito.'),
            if(habitual.isNotEmpty)DropdownButtonFormField<String>(
              key:ValueKey('collector-routine-${selectedRoute?.id}'),
              initialValue:selectedRoute?.id,isExpanded:true,
              decoration:const InputDecoration(labelText:'Circuito habitual',border:OutlineInputBorder()),
              items:[for(final r in habitual)DropdownMenuItem(value:r.id,
                child:Text(r.name,overflow:TextOverflow.ellipsis))],
              onChanged:(id)=>setState((){selectedRoutineId=id;_lastFitKey=null;})),
            if(selectedRoute!=null)...[
              const SizedBox(height:8),
              PickupHours(selectedRoute),
              Text('${selectedRoute.stops.length} paradas · ${selectedRoute.brigadeName}',
                style:const TextStyle(fontSize:12,color:Colors.black54)),
            ],
          ])),
        const SizedBox(height:14),
        Row(children:[
          Expanded(child:Text(routineMode?'Ruta habitual del distrito':'Ubicación de mis tareas',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800))),
          if(!routineMode)TextButton.icon(onPressed:assignedTrip.length<2?null:()=>setState(()=>showRoute=!showRoute),
            icon:Icon(showRoute?Icons.visibility_off_outlined:Icons.alt_route),
            label:Text(showRoute?'Ocultar ruta':'Ver ruta')),
        ]),
        const SizedBox(height:5),
        SizedBox(height:320,child:ClipRRect(borderRadius:BorderRadius.circular(18),
          child:Stack(children:[
            FlutterMap(mapController:controller,
              options:MapOptions(initialCenter:center,initialZoom:14.5,
                onMapReady:(){_mapReady=true;_lastFitKey=null;_fitVisible(trip,signature);},
                initialCameraFit:trip.length>1?CameraFit.bounds(
                  bounds:LatLngBounds.fromPoints(trip),padding:const EdgeInsets.all(42),maxZoom:15.5):null),
              children:[
                TileLayer(urlTemplate:_tileUrl,userAgentPackageName:'com.unsaac.cusco_limpio_flutter'),
                if(road!=null)StreetLine(road,routineMode?const Color(0xFFE78310):_green),
                MarkerLayer(markers:[
                  if(routineMode)for(final report in nearRoutine)Marker(
                    point:report.location,width:34,height:34,
                    child:GestureDetector(
                      onTap:()=>_reportDetail(context,widget.store,report),
                      child:Tooltip(message:'Reporte cercano: ${displayReportTitle(report)}',
                        child:const CircleAvatar(backgroundColor:Color(0xFF6D4AA3),
                          child:Icon(Icons.report_outlined,color:Colors.white,size:19))))),
                  if(routineMode && selectedRoute!=null)
                    for(int i=0;i<selectedRoute.stops.length;i++)Marker(
                      point:displayStops[i],width:30,height:30,
                      child:Tooltip(message:selectedRoute.stops[i].name,
                        child:CircleAvatar(backgroundColor:const Color(0xFFD88A27),
                          child:Text('${i+1}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))))),
                  if(!routineMode)for(int i=0;i<points.length;i++)Marker(
                    point:points[i].location,width:44,height:44,
                    child:GestureDetector(
                      onTap:()=>_reportDetail(context,widget.store,points[i]),
                      child:CircleAvatar(backgroundColor:statusColor(points[i].status),
                        child:Text('${i+1}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900))))),
                  if(me!=null)Marker(point:me!,width:42,height:42,
                    child:const Icon(Icons.my_location,size:35,color:Colors.blue)),
                ]),
                const SimpleAttributionWidget(source:Text(_tileCredits)),
              ]),
            Positioned(right:12,bottom:12,child:FloatingActionButton.small(
              heroTag:'collector-gps-v84',backgroundColor:Colors.white,tooltip:'Ir a mi ubicación',
              onPressed:locating?null:locate,
              child:locating?const CircularProgressIndicator(strokeWidth:2):
                const Icon(Icons.my_location,color:_green))),
          ]))),
        const SizedBox(height:7),
        if(routineMode||showRoute)roadStatus,
        Padding(padding:const EdgeInsets.symmetric(vertical:4),
          child:Align(alignment:Alignment.centerRight,child:TextButton.icon(
            onPressed:trip.isEmpty?null:(){
              if(trip.length==1){controller.move(trip.first,16);return;}
              controller.fitCamera(CameraFit.bounds(
                bounds:LatLngBounds.fromPoints(trip),padding:const EdgeInsets.all(44),maxZoom:16));
            },
            icon:const Icon(Icons.zoom_out_map),label:const Text('Ver todos los puntos')))),
        if(routineMode && selectedRoute!=null && nearRoutine.isNotEmpty)
          Card(color:const Color(0xFFF0EDF8),child:ListTile(
            leading:const Icon(Icons.add_location_alt_outlined,color:Color(0xFF6D4AA3)),
            title:Text('${nearRoutine.length} incidencia(s) adicionales próximas al circuito'),
            subtitle:const Text('Marcadores morados: reportes asignados. Son paradas sugeridas, no alteran la ruta habitual.'))),
        if(routineMode && selectedRoute!=null)ExpansionTile(
          title:Text('Paradas de ${selectedRoute.name}',style:const TextStyle(fontWeight:FontWeight.w700)),
          children:[for(var i=0;i<selectedRoute.stops.length;i++)ListTile(
            leading:CircleAvatar(radius:15,child:Text('${i+1}')),
            title:Text(selectedRoute.stops[i].name),
            onTap:(){controller.move(displayStops[i],16);})]),
        const SizedBox(height:9),
        const Text('Tareas de mi brigada',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
        const SizedBox(height:6),
        if(points.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(20),
          child:Text('No tienes tareas activas. La municipalidad asignará los reportes a tu brigada.'))),
        for(int i=0;i<points.length;i++)_taskCard(context,points[i],i+1),
        const SizedBox(height:10),
      ]);
      });
    });

  Widget _taskCard(BuildContext context,CleanReport r,int number){
    final routeSuggestion=suggestClosestRoute(point:r.location,district:r.district,
      routes:widget.routesStore.forDistrict(r.district));
    final hasPhoto=(widget.store.proofPaths[r.id]??'').isNotEmpty;
    return Card(margin:const EdgeInsets.only(bottom:12),child:Padding(
      padding:const EdgeInsets.all(13),child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            ClipRRect(borderRadius:BorderRadius.circular(12),child:reportPhoto(r.photo,width:94,height:100)),
            const SizedBox(width:12),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('$number. ${displayReportTitle(r)}',maxLines:2,overflow:TextOverflow.ellipsis,
                style:const TextStyle(fontSize:15,fontWeight:FontWeight.w900)),
              const SizedBox(height:5),
              Text(displayReportAddress(r),
                maxLines:2,overflow:TextOverflow.ellipsis),
              const SizedBox(height:5),
              Text('${r.district} · N.º ${r.id.substring(0,8).toUpperCase()}',
                style:const TextStyle(color:Colors.black54,fontSize:11)),
            ])),
          ]),
          const SizedBox(height:8),
          Wrap(spacing:6,runSpacing:6,children:[
            Chip(label:Text(r.status),visualDensity:VisualDensity.compact,
              side:BorderSide(color:statusColor(r.status))),
            Chip(label:Text('Prioridad ${r.priority}'),visualDensity:VisualDensity.compact),
            if(r.isDemo)const Chip(label:Text('Caso de prueba'),visualDensity:VisualDensity.compact),
          ]),
          Text(r.description,maxLines:3,overflow:TextOverflow.ellipsis),
          const SizedBox(height:8),
          Container(padding:const EdgeInsets.all(9),decoration:BoxDecoration(
            color:const Color(0xFFF0F6F2),borderRadius:BorderRadius.circular(9)),
            child:Row(children:[const Icon(Icons.alt_route,color:_green,size:18),
              const SizedBox(width:7),Expanded(child:Text(routeMatchExplanation(routeSuggestion),
                style:const TextStyle(fontSize:11)))])),
          const SizedBox(height:10),
          Wrap(spacing:8,runSpacing:8,children:[
            OutlinedButton.icon(onPressed:()=>_reportDetail(context,widget.store,r),
              icon:const Icon(Icons.visibility_outlined),label:const Text('Ver detalle')),
            if(r.status=='Asignado')FilledButton.icon(
              onPressed:starting?null:()=>start(r),
              icon:const Icon(Icons.play_arrow),label:const Text('Comenzar')),
            if(r.status=='En atención'||(r.status=='Por verificar'&&!hasPhoto))
              FilledButton.icon(onPressed:()=>showProofDialog(r),
                icon:const Icon(Icons.add_a_photo_outlined),
                label:Text(hasPhoto?'Actualizar evidencia':'Subir foto de atención')),
          ]),
          if(r.status=='Por verificar'&&hasPhoto)const Padding(
            padding:EdgeInsets.only(top:8),child:Text(
              'Fotografía enviada. Esperando revisión de la municipalidad.',
              style:TextStyle(fontSize:12,color:_green))),
          if(r.status=='Por verificar'&&!hasPhoto)const Padding(
            padding:EdgeInsets.only(top:8),child:Text(
              'Visita antigua sin fotografía. Agrega evidencia para completar la atención.',
              style:TextStyle(fontSize:12,color:Colors.deepOrange))),
        ])));
  }
}

class _CollectionProofDialog extends StatefulWidget {
  final DataStore store;
  final CleanReport report;
  const _CollectionProofDialog({required this.store,required this.report});
  @override State<_CollectionProofDialog> createState()=>_CollectionProofDialogState();
}
class _CollectionProofDialogState extends State<_CollectionProofDialog> {
  final note=TextEditingController();
  XFile? photo;
  bool sending=false;
  String? error;
  @override void dispose(){note.dispose();super.dispose();}

  Future<void> selectPhoto(ImageSource source) async {
    try{
      final picked=await ImagePicker().pickImage(source:source,imageQuality:82,maxWidth:1600);
      if(picked!=null && mounted)setState(()=>photo=picked);
    }catch(e){if(mounted)setState(()=>error='No se pudo abrir la cámara o galería: $e');}
  }

  Future<void> save() async {
    if(sending)return;
    if(photo==null){setState(()=>error='Debes tomar o elegir una fotografía del trabajo realizado.');return;}
    if(note.text.trim().length<10){setState(()=>error='Describe el trabajo en al menos diez caracteres.');return;}
    setState((){sending=true;error=null;});
    try{
      await widget.store.submitCollectionEvidence(widget.report,photo!,note.text);
      if(mounted)Navigator.pop(context,true);
    }catch(e){if(mounted)setState(()=>error='No se pudo enviar la evidencia: $e');}
    finally{if(mounted)setState(()=>sending=false);}
  }

  @override Widget build(BuildContext context)=>AlertDialog(
    title:const Text('Registrar atención con fotografía'),
    content:SizedBox(width:420,child:SingleChildScrollView(child:Column(
      mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(displayReportTitle(widget.report),maxLines:2,overflow:TextOverflow.ellipsis),
        const SizedBox(height:8),
        const Text('Adjunta una fotografía real de cómo quedó el lugar después de recoger los residuos.',
          style:TextStyle(fontSize:13)),
        const SizedBox(height:12),
        if(photo!=null)FutureBuilder<Uint8List>(future:photo!.readAsBytes(),
          builder:(ctx,snapshot)=>snapshot.hasData
            ?Image.memory(snapshot.data!,height:160,width:double.infinity,fit:BoxFit.cover)
            :const SizedBox(height:100,child:Center(child:CircularProgressIndicator()))),
        const SizedBox(height:7),
        Wrap(spacing:8,runSpacing:8,children:[
          OutlinedButton.icon(onPressed:sending?null:()=>selectPhoto(ImageSource.camera),
            icon:const Icon(Icons.camera_alt_outlined),label:const Text('Cámara')),
          OutlinedButton.icon(onPressed:sending?null:()=>selectPhoto(ImageSource.gallery),
            icon:const Icon(Icons.photo_library_outlined),label:const Text('Galería')),
        ]),
        const SizedBox(height:10),
        TextField(controller:note,maxLines:3,enabled:!sending,
          decoration:const InputDecoration(labelText:'Trabajo realizado',
            hintText:'Ej.: Retiramos las bolsas y limpiamos la vereda.',
            border:OutlineInputBorder())),
        if(error!=null)Padding(padding:const EdgeInsets.only(top:9),
          child:Text(error!,style:const TextStyle(color:Colors.red,fontSize:12))),
      ]))),
    actions:[
      TextButton(onPressed:sending?null:()=>Navigator.pop(context,false),child:const Text('Cancelar')),
      FilledButton.icon(onPressed:sending?null:save,
        icon:const Icon(Icons.cloud_upload_outlined),
        label:Text(sending?'Enviando...':'Enviar para verificación')),
    ],
  );
}

String dateLabel(DateTime value) => '${value.day.toString().padLeft(2,'0')}/${value.month.toString().padLeft(2,'0')}/${value.year}';

class _HistorySummary extends StatelessWidget {
  final DataStore store;
  final String? district;
  const _HistorySummary({required this.store,this.district});
  @override Widget build(BuildContext context){
    final ordered=[...store.reports.where((r)=>district==null||r.district==district)]..sort((a,b)=>b.createdAt.compareTo(a.createdAt));
    final recent=ordered.take(3).toList();
    return Card(child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Row(children:[Icon(Icons.history_toggle_off,color:_green),SizedBox(width:9),Text('Actividad reciente',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold))]),
      const SizedBox(height:6),
      if(!store.loaded)const Padding(padding:EdgeInsets.all(12),child:LinearProgressIndicator()),
      if(store.loaded && recent.isEmpty)const Padding(padding:EdgeInsets.all(8),child:Text('Todavía no hay actividad registrada.')),
      for(final r in recent)ListTile(dense:true,contentPadding:EdgeInsets.zero,
        title:Text(displayReportTitle(r),maxLines:1,overflow:TextOverflow.ellipsis),
        subtitle:Text('${dateLabel(r.createdAt)} · ${r.district}'),
        trailing:Text(r.status,style:TextStyle(fontSize:11,color:statusColor(r.status))),
      ),
    ])));
  }
}

class DistrictRoutesView extends StatefulWidget {
  final DistrictRouteStore store;
  final DataStore reportsStore;
  final String? district; // Municipalidad tiene un distrito fijo.
  final bool canEdit;
  const DistrictRoutesView({super.key,required this.store,required this.reportsStore,
    this.district,this.canEdit=false});
  @override State<DistrictRoutesView> createState() => _DistrictRoutesViewState();
}
class _DistrictRoutesViewState extends State<DistrictRoutesView> {
  late String selectedDistrict;
  String? selectedRouteId;
  @override void initState() {
    super.initState();
    selectedDistrict = widget.district ?? 'Cusco';
  }
  @override void didUpdateWidget(covariant DistrictRoutesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.district != widget.district) {
      selectedDistrict = widget.district ?? 'Cusco';
      selectedRouteId = null;
    }
  }
  void message(String value) {
    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value)));
  }
  Future<String?> askText(String title, String current) async {
    final ctrl = TextEditingController(text:current);
    final result = await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(title), content:TextField(controller:ctrl,autofocus:true,maxLength:90),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,ctrl.text.trim()),child:const Text('Guardar'))]));
    ctrl.dispose();return result;
  }
  Future<void> newRoute() async {
    final title=await askText('Nueva ruta de $selectedDistrict','Circuito ${widget.store.forDistrict(selectedDistrict).length+1}');
    if(title==null||title.isEmpty)return;
    await widget.store.addRoute(selectedDistrict,title);
    if(!mounted)return;
    setState(()=>selectedRouteId=widget.store.forDistrict(selectedDistrict).last.id);
    message('Ruta borrador guardada en Supabase. Agrega paradas y publícala cuando esté validada.');
  }
  Future<void> editRoute(DistrictRoute route) async {
    final title=await askText('Nombre del recorrido',route.name);
    if(title==null||title.isEmpty)return;
    final days=await askText('Días de operación',route.displayDays);
    if(days==null)return;
    final hours=await askText('Horario',route.displayHours);
    if(hours==null)return;
    if(widget.store.isSample(route)){message('Crea una ruta nueva: esta referencia no se puede editar.');return;}
    route.name=title;route.days=days;route.hours=hours;
    try{await widget.store.save(route);}catch(e){message('No se pudo guardar: $e');}
  }
  Future<void> addStop(DistrictRoute route, LatLng point) async {
    final name=await askText('Nueva parada','Parada ${route.stops.length+1}');
    if(name==null||name.isEmpty)return;
    if(widget.store.isSample(route)){message('Crea una ruta nueva antes de añadir paradas.');return;}
    route.stops.add(DistrictStop(name,point.latitude,point.longitude));
    try{await widget.store.save(route,stopsChanged:true);message('Parada guardada en Supabase.');}catch(e){message('Error: $e');}
  }
  Future<void> deleteRoute(DistrictRoute route) async {
    if(widget.store.isSample(route)){message('No se elimina la referencia visual de ejemplo.');return;}
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('¿Eliminar ruta?'),content:Text('Se eliminará ${route.name} de Supabase. Verifica que no sea una ruta activa.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Eliminar'))]));
    if(confirmed!=true)return;
    try{await widget.store.deleteRoute(route);setState(()=>selectedRouteId=null);}catch(e){message('Error: $e');}
  }
  @override Widget build(BuildContext context) {
    return AnimatedBuilder(animation:widget.store,builder:(context,child){
      final routes=widget.store.forDistrict(selectedDistrict);
      if(routes.isEmpty)return const Center(child:Text('No hay recorridos en este distrito.'));
      final route=routes.where((r)=>r.id==selectedRouteId).firstOrNull ?? routes.first;
      final districtInfo=districtByName(selectedDistrict)!;
      final districtReports=widget.reportsStore.reports.where((r)=>r.district==selectedDistrict).toList();
      return StreetBuilder(input:route.points,builder:(road,roadStatus){
      final points=road?.line??route.points;
      final displayStops=road?.stops??route.points;
      final nearUnassigned=widget.reportsStore.reports.where((r){
        if(r.district!=selectedDistrict||r.status!='Pendiente')return false;
        final closest=suggestClosestRoute(point:r.location,district:r.district,routes:routes);
        return closest!=null && closest.isNear && closest.route.id==route.id;
      }).toList();
      return ListView(padding:const EdgeInsets.all(14),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(
          gradient:const LinearGradient(colors:[Color(0xFF104A3A),Color(0xFF21866B)]),
          borderRadius:BorderRadius.circular(20)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Rutas por municipalidad',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.bold)),
            const SizedBox(height:6),
            Text('Provincia del Cusco · ${cuscoDistricts.length} distritos',style:const TextStyle(color:Colors.white70)),
            const SizedBox(height:8),
            const Text('Elige un circuito para ver sus paradas y turnos de recolección.',style:TextStyle(color:Colors.white)),
          ])),
        const SizedBox(height:14),

        if(widget.district==null) DropdownButtonFormField<String>(
          initialValue:selectedDistrict,
          decoration:const InputDecoration(labelText:'Municipalidad / distrito',border:OutlineInputBorder()),
          items:[for(final d in cuscoDistricts)DropdownMenuItem(value:d.name,child:Text('${d.name} · ${d.ubigeo}'))],
          onChanged:(v){if(v!=null)setState((){selectedDistrict=v;selectedRouteId=null;});},
        ) else Card(child:ListTile(leading:const Icon(Icons.location_city,color:_green),
          title:Text('Municipalidad de $selectedDistrict'),subtitle:Text('UBIGEO ${districtInfo.ubigeo} · Área de gestión asignada'))),
        const SizedBox(height:10),
        Row(children:[Expanded(child:Text('${routes.length} ruta(s) · ${districtReports.length} reporte(s) del distrito',style:const TextStyle(fontWeight:FontWeight.bold))),
          if(widget.canEdit)IconButton(onPressed:newRoute,tooltip:'Crear ruta municipal',icon:const Icon(Icons.add_circle,color:_green))]),
        if(routes.length>1) Padding(
          padding:const EdgeInsets.symmetric(vertical:8),
          child:DropdownButtonFormField<String>(
            key:ValueKey('route-select-$selectedDistrict-$selectedRouteId'),
            initialValue:route.id,
            isExpanded:true,
            decoration:const InputDecoration(
              labelText:'Selecciona un circuito',
              prefixIcon:Icon(Icons.alt_route),border:OutlineInputBorder()),
            items:[for(final r in routes)DropdownMenuItem(
              value:r.id,child:Text(r.name,overflow:TextOverflow.ellipsis,maxLines:1))],
            onChanged:(value)=>setState(()=>selectedRouteId=value),
          ),
        ),
        Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(route.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
          PickupHours(route),
          Text('Referencias: ${route.stops.length} · Distrito: $selectedDistrict'),
          const SizedBox(height:5),
          Text('Brigada del recorrido: ${route.brigadeName}',style:const TextStyle(fontWeight:FontWeight.w600)),
          if(widget.canEdit&&!widget.store.isSample(route)) Padding(padding:const EdgeInsets.only(top:10),
            child:DropdownButtonFormField<String>(
              key:ValueKey('route-brigade-${route.id}-${route.brigadeName}'),
              initialValue:route.brigadeName=='Brigada $selectedDistrict'?route.brigadeName:'Sin asignar',
              decoration:const InputDecoration(labelText:'Asignar circuito a brigada',border:OutlineInputBorder()),
              items:['Sin asignar','Brigada $selectedDistrict'].map((b)=>DropdownMenuItem(value:b,child:Text(b))).toList(),
              onChanged:(value)async{
                if(value==null)return;
                try{await widget.store.assignRouteBrigade(route,value);message('Circuito asignado correctamente.');}
                catch(e){message('No se pudo asignar el circuito: $e');}
              },
            )),
          if(widget.canEdit)Wrap(spacing:8,children:[
            TextButton.icon(onPressed:()=>editRoute(route),icon:const Icon(Icons.edit),label:const Text('Editar ruta y horario')),
            if(!widget.store.isSample(route)) TextButton.icon(onPressed:()async{try{await widget.store.publishRoute(route);message('Ruta publicada para ciudadanos.');}catch(e){message('No se pudo publicar: $e');}},icon:const Icon(Icons.public),label:const Text('Publicar ruta')),
            TextButton.icon(onPressed:()=>deleteRoute(route),icon:const Icon(Icons.delete_outline),label:const Text('Eliminar ruta')),
          ]),
        ]))),
        if(nearUnassigned.isNotEmpty)Card(color:const Color(0xFFEAF6EE),child:Padding(
          padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[const Icon(Icons.notification_important_outlined,color:_green),
              const SizedBox(width:8),Expanded(child:Text(
                '${nearUnassigned.length} reporte(s) pendientes próximos a este circuito',
                style:const TextStyle(fontWeight:FontWeight.bold)))]),
            const SizedBox(height:5),
            const Text('Candidatos a incluir en el trabajo habitual. La asignación no es automática.',style:TextStyle(fontSize:11)),
            for(final candidate in nearUnassigned.take(3))ListTile(dense:true,
              title:Text(displayReportTitle(candidate),maxLines:1,overflow:TextOverflow.ellipsis),
              subtitle:Text(displayReportAddress(candidate),maxLines:1,overflow:TextOverflow.ellipsis),
              onTap:()=>_reportDetail(context,widget.reportsStore,candidate)),
          ]))),
        const SizedBox(height:8),
        SizedBox(height:355,child:ClipRRect(borderRadius:BorderRadius.circular(16),child:FlutterMap(
          key:ValueKey('$selectedDistrict-${route.id}-${RoadRouting.key(route.points)}-${road?.line.length}'),
          options:MapOptions(
            initialCenter:LatLng(districtInfo.lat,districtInfo.lng),
            initialZoom:14,
            initialCameraFit:points.length>1?CameraFit.bounds(
              bounds:LatLngBounds.fromPoints(points),
              padding:const EdgeInsets.all(42),maxZoom:15.3):null,
            onLongPress:widget.canEdit?(tap,point)=>addStop(route,point):null,
          ),children:[
            TileLayer(urlTemplate:_tileUrl,
              userAgentPackageName:'com.unsaac.cusco_limpio_flutter'),
            if(road!=null)StreetLine(road,const Color(0xFF197F67)),
            MarkerLayer(markers:[
              if(route.stops.isNotEmpty)Marker(point:displayStops.first,width:30,height:30,
                child:Tooltip(message:'Inicio: ${route.stops.first.name}',
                  child:const CircleAvatar(backgroundColor:Color(0xFF167A57),
                    child:Icon(Icons.play_arrow,size:18,color:Colors.white)))),
              if(route.stops.length>1)Marker(point:displayStops.last,width:30,height:30,
                child:Tooltip(message:'Fin: ${route.stops.last.name}',
                  child:const CircleAvatar(backgroundColor:Color(0xFFAC562D),
                    child:Icon(Icons.flag,size:17,color:Colors.white)))),
              for(int i=1;i<displayStops.length-1;i++)Marker(
                point:displayStops[i],width:26,height:26,
                child:Tooltip(message:route.stops[i].name,child:CircleAvatar(
                  backgroundColor:_green,child:Text('${i+1}',style:const TextStyle(
                    fontSize:12,color:Colors.white,fontWeight:FontWeight.bold))))),
              for(final r in districtReports)Marker(point:r.location,width:26,height:28,
                child:Tooltip(message:r.address,child:Icon(Icons.report_problem,color:statusColor(r.status),size:25))),
            ]),const SimpleAttributionWidget(source:Text(_tileCredits)),
          ]))),
        const SizedBox(height:9),
        if(widget.canEdit)const Text('Mantén pulsado el mapa para añadir una parada en una ruta nueva. Los cambios se guardan en Supabase.',style:TextStyle(color:_green,fontWeight:FontWeight.w600)),
        const SizedBox(height:6),
        roadStatus,
        const SizedBox(height:12),
        ExpansionTile(
          initiallyExpanded:false,
          title:Text('Ver referencias del recorrido (${route.stops.length})',
            style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
          subtitle:const Text('Ocultas para no saturar el mapa'),
          children:[
        for(int i=0;i<route.stops.length;i++)Card(child:ListTile(
          leading:CircleAvatar(child:Text('${i+1}')),
          title:Text(route.stops[i].name),
          subtitle:Text('${displayStops[i].latitude.toStringAsFixed(5)}, ${displayStops[i].longitude.toStringAsFixed(5)}'),
          trailing:widget.canEdit&&!widget.store.isSample(route)?IconButton(tooltip:'Eliminar parada',icon:const Icon(Icons.delete_outline),
            onPressed:route.stops.length<=1?null:()async{route.stops.removeAt(i);try{await widget.store.save(route,stopsChanged:true);}catch(e){message('No se pudo eliminar: $e');}}):null,
        )),
        ]),
        const SizedBox(height:12),
        Text('Incidencias en $selectedDistrict',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        if(districtReports.isEmpty)const Card(child:ListTile(title:Text('Sin incidencias registradas en este distrito'))),
        for(final report in districtReports)ReportCard(report:report,onTap:()=>_reportDetail(context,widget.reportsStore,report)),
      ]);
      });
    });
  }
}
