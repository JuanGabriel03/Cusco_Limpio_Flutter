import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'district_data.dart';

// El nombre de la clase se mantiene por compatibilidad con las vistas de v6.
// Toda la identidad y autorización proceden de Supabase Auth + PostgreSQL RLS.
class DemoUser {
  final String id, name, email, role, brigade, district;
  const DemoUser({required this.id,required this.name,required this.email,
    required this.role,required this.brigade,required this.district});
}

class DemoAuth extends ChangeNotifier {
  final client=Supabase.instance.client;
  late final StreamSubscription<AuthState> _subscription;
  DemoUser? current;
  bool ready=false;
  bool recoveryRequired=false;
  static const callbackUrl='cuscolimpio://auth-callback';
  List<DemoUser> _users=[];
  List<DemoUser> get users => List.unmodifiable(_users);
  Future<void> initialize() async {
    _subscription=client.auth.onAuthStateChange.listen((event) {
      if(event.event==AuthChangeEvent.passwordRecovery) {
        recoveryRequired=true; notifyListeners(); refreshCurrent();
      } else if(event.event==AuthChangeEvent.signedOut) {
        current=null; _users=[]; notifyListeners();
      } else if (event.event==AuthChangeEvent.signedIn ||
                 event.event==AuthChangeEvent.tokenRefreshed ||
                 event.event==AuthChangeEvent.userUpdated) {
        refreshCurrent();
      }
    });
    try {await refreshCurrent();} finally {ready=true;notifyListeners();}
  }
  Future<void> refreshCurrent() async {
    final authUser=client.auth.currentUser;
    if(authUser==null) {current=null;_users=[];notifyListeners();return;}
    try {
      final row=await client.from('profiles').select('id,full_name,email,role,is_active,district_id,districts(name)').eq('id',authUser.id).single();
      final active=row['is_active']==true;
      if(!active) {
        await client.auth.signOut();
        current=null;notifyListeners();return;
      }
      String brigade='';
      if(row['role']=='collector') {
        final members=await client.from('brigade_members')
          .select('brigades(name)').eq('collector_id',authUser.id).eq('is_active',true).limit(1);
        if(members.isNotEmpty) {
          final b=members.first['brigades'];
          if(b is Map) brigade=(b['name']??'').toString();
        }
      }
      final districtRow=row['districts'];
      current=DemoUser(id:authUser.id,name:(row['full_name']??'').toString(),
        email:(row['email']??authUser.email??'').toString(),
        role:(row['role']=='municipality'?'municipal':(row['role']??'citizen')).toString(),brigade:brigade,
        district: districtRow is Map?(districtRow['name']??'').toString():'');
      if(current!.role=='admin') {await refreshUsers();} else {_users=[];}
      notifyListeners();
    } catch (error) {
      // Una falla de red NO autoriza entrar con un rol de demostración.
      current=null;notifyListeners();
      debugPrint('No se pudo cargar el perfil seguro: $error');
    }
  }
  Future<void> refreshUsers() async {
    if(current?.role!='admin') return;
    final rows=await client.from('profiles')
      .select('id,full_name,email,role,districts(name)').order('created_at',ascending:false);
    // Mostrar las brigadas reales en el panel administrativo, no nombres vacíos.
    final assigned=await client.from('brigade_members')
      .select('collector_id,brigades(name)').eq('is_active',true);
    final brigadeByCollector=<String,String>{};
    for(final membership in assigned){
      final brigade=membership['brigades'];
      if(brigade is Map){
        brigadeByCollector[(membership['collector_id']??'').toString()]=
          (brigade['name']??'').toString();
      }
    }
    _users=[for(final row in rows)
      DemoUser(id:(row['id']??'').toString(),name:(row['full_name']??'').toString(),
        email:(row['email']??'').toString(),role:(row['role']=='municipality'?'municipal':(row['role']??'citizen')).toString(),
        brigade:brigadeByCollector[(row['id']??'').toString()]??'',
        district:row['districts'] is Map?((row['districts'] as Map)['name']??'').toString():'')];
    notifyListeners();
  }
  Future<String?> signIn(String email,String password) async {
    try {
      await client.auth.signInWithPassword(email:email.trim(),password:password);
      await refreshCurrent();
      return current==null?'No se pudo cargar tu perfil. Revisa la conexión o permisos.':null;
    } on AuthException catch(e) {return e.message;} catch(e) {return 'Error de conexión: $e';}
  }
  Future<String?> signUp(String name,String email,String password) async {
    try {
      final response=await client.auth.signUp(
        email:email.trim(),password:password,
        emailRedirectTo:kIsWeb?null:callbackUrl,
        data:{'full_name':name.trim()});
      if(response.session==null) {
        return '¡Registro enviado! Revisa tu correo y confirma el enlace. Después vuelve para iniciar sesión.';
      }
      await refreshCurrent();
      return null;
    } on AuthException catch(e) {return e.message;} catch(e) {return 'No se pudo registrar: $e';}
  }
  Future<String?> resetPassword(String email) async {
    try {
      await client.auth.resetPasswordForEmail(email.trim(),
        redirectTo:kIsWeb?null:callbackUrl);
      return 'Si el correo está registrado, recibirás instrucciones para recuperar tu contraseña.';
    } on AuthException catch(e) {return e.message;} catch(e) {return 'Error al solicitar recuperación: $e';}
  }
  // Invitación real mediante Edge Function protegida, sin exponer service_role.
  // La contraseña personal se establece desde el enlace de invitación recibido.
  Future<String?> inviteStaff(String name,String email,String role,String district) async {
    if(current?.role!='admin') return 'Solo el administrador puede invitar personal.';
    final districtInfo=districtByName(district);
    if(districtInfo==null) return 'Selecciona un distrito válido.';
    final slug=districtInfo.name.toLowerCase().replaceAll(' ','-')
      .replaceAll('ó','o').replaceAll('á','a').replaceAll('é','e');
    try {
      final response=await client.functions.invoke('invite-staff',body:{
        'name':name.trim(),'email':email.trim().toLowerCase(),
        'role':role=='municipal'?'municipality':role,'district_slug':slug,
      });
      if(response.status!=200) {
        final data=response.data;
        if(data is Map && data['error']!=null) return data['error'].toString();
        return 'No se pudo enviar la invitación (HTTP ${response.status}).';
      }
      await refreshUsers();
      return null;
    } on FunctionException catch(e) {
      final data=e.details;
      if(data is Map && data['error']!=null) return data['error'].toString();
      return 'Error de invitación: $e';
    } catch(e) { return 'Error de red o servidor: $e'; }
  }
  // Crea cuentas ficticias de evaluación usando la API administrativa del servidor.
  // No requiere ni incluye la clave service_role en el cliente.
  Future<Map<String,dynamic>> provisionDemoStaff() async {
    if(current?.role!='admin') return {'error':'Solo un administrador puede crear cuentas de prueba.'};
    try {
      final response=await client.functions.invoke('provision-demo-staff',
        body:{'confirm':'CREAR_CUENTAS_DEMO'});
      final data=response.data;
      if(data is! Map) return {'error':'El servidor no devolvió un resultado válido.'};
      final result=Map<String,dynamic>.from(data);
      if(response.status>=400) return {'error':result['error']?.toString()??'HTTP ${response.status}'};
      await refreshUsers();
      return result;
    } on FunctionException catch(e) {
      final details=e.details;
      if(details is Map && details['error']!=null) {
        return {'error':details['error'].toString()};
      }
      return {'error':'No se pudieron crear las cuentas: $e'};
    } catch(e) {return {'error':'Error de conexión: $e'};}
  }

  // Transición segura: crear otro administrador ANTES de retirar este rol.
  // El backend confirma el rol en Supabase; nunca se envía una clave service_role.
  Future<Map<String,dynamic>> transitionAdmin(String action) async {
    if(current?.role!='admin') return {'error':'No autorizado'};
    final confirmation=action=='create'?'CREAR_ADMIN_SEPARADO':'CONVERTIR_MI_CUENTA_EN_CIUDADANO';
    try {
      final response=await client.functions.invoke('admin-account-transition',
        body:{'action':action,'confirm':confirmation});
      if(response.data is! Map) return {'error':'Respuesta no válida del servidor'};
      final result=Map<String,dynamic>.from(response.data as Map);
      if(response.status>=400) return {'error':result['error']?.toString()??'HTTP ${response.status}'};
      if(action=='demote' && result['ok']==true){
        await signOut();
      } else {
        await refreshUsers();
      }
      return result;
    } on FunctionException catch(e) {
      final details=e.details;
      if(details is Map&&details['error']!=null)return {'error':details['error'].toString()};
      return {'error':'No se pudo actualizar la cuenta: $e'};
    } catch(e){return {'error':'Error de conexión: $e'};}
  }

  Future<String?> updateStaff(String id,String role,String brigade,{String? district}) async {
    if(current?.role!='admin')return 'No autorizado';
    if(current?.id==id)return 'No puedes modificar tus propios permisos desde la lista de usuarios.';
    try {
      String? slug;
      if(role=='municipal'||role=='collector') {
        final d=districtByName(district??'');
        if(d==null)return 'Selecciona el distrito del personal.';
        slug=d.name.toLowerCase().replaceAll(' ','-').replaceAll('ó','o').replaceAll('á','a').replaceAll('é','e');
      }
      String? brigadeId;
      if(role=='collector'&&brigade.isNotEmpty&&slug!=null) {
        final rows=await client.from('brigades').select('id,districts!inner(slug)')
          .eq('name',brigade).eq('districts.slug',slug).limit(1);
        if(rows.isNotEmpty) brigadeId=rows.first['id'] as String;
      }
      final districtRow=slug==null?null:(await client.from('districts').select('id').eq('slug',slug).single());
      final districtId=districtRow==null?null:districtRow['id'] as String;
      await client.from('profiles').update({
        'role':role=='municipal'?'municipality':role,
        'district_id':districtId,'updated_at':DateTime.now().toUtc().toIso8601String(),
      }).eq('id',id);
      await client.from('brigade_members').delete().eq('collector_id',id);
      if(role=='collector'&&brigadeId!=null) {
        await client.from('brigade_members').insert({'brigade_id':brigadeId,'collector_id':id});
      }
      await refreshUsers();
      return null;
    } on PostgrestException catch(e) {return e.message;} catch(e) {return '$e';}
  }
  Future<String?> deleteUser(String id) async {
    if(current?.role!='admin')return 'No autorizado';
    if(current?.id==id)return 'No puedes desactivar tu propia cuenta.';
    // Desactivación segura: no se borra la cuenta de Auth ni se pierden reportes.
    try {
      await client.from('profiles').update({'is_active':false,
        'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id);
      await refreshUsers();return null;
    } on PostgrestException catch(e) {return e.message;} catch(e) {return '$e';}
  }
  Future<void> signOut() async {await client.auth.signOut();current=null;_users=[];notifyListeners();}
  @override void dispose(){_subscription.cancel();super.dispose();}
}

class EntryPage extends StatefulWidget {
 final DemoAuth auth;
 const EntryPage({super.key,required this.auth});
 @override State<EntryPage> createState()=>_EntryPageState();
}
class _EntryPageState extends State<EntryPage> {
 final form=GlobalKey<FormState>();
 final name=TextEditingController(),email=TextEditingController(),password=TextEditingController();
 bool register=false,busy=false,hidden=true;
 @override void dispose(){name.dispose();email.dispose();password.dispose();super.dispose();}
 Future<void> submit() async {
   if(!form.currentState!.validate()) return;
   setState(()=>busy=true);
   final message=register
      ? await widget.auth.signUp(name.text,email.text,password.text)
      : await widget.auth.signIn(email.text,password.text);
   if(!mounted)return;
   setState(()=>busy=false);
   if(message!=null) showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(message.startsWith('¡Registro')?'Confirma tu correo':'Aviso'),
      content:Text(message),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Entendido'))]));
 }
 Future<void> recover() async {
   if(email.text.trim().isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Primero escribe tu correo.')));return;
   }
   final message=await widget.auth.resetPassword(email.text);
   if(mounted)showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
     title:const Text('Recuperar contraseña'),content:Text(message??''),
     actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Entendido'))]));
 }
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFF4F8F5),body:SafeArea(
   child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
     child:ListView(padding:const EdgeInsets.all(24),children:[
       Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(
         gradient:const LinearGradient(colors:[Color(0xFF103D32),Color(0xFF217E60)]),borderRadius:BorderRadius.circular(24)),
         child:Row(children:[
           Container(
             width:64,height:64,padding:const EdgeInsets.all(8),
             decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18)),
             child:Image.asset('assets/images/logo_cusco_limpio.png',fit:BoxFit.contain),
           ),
           const SizedBox(width:14),
           const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
             Text('Cusco Limpio',style:TextStyle(color:Colors.white,fontSize:29,fontWeight:FontWeight.bold)),
             SizedBox(height:4),
             Text('Reportes y recolección coordinados por distrito.',style:TextStyle(color:Colors.white70))
           ])),
         ])),
       const SizedBox(height:22),
       Text(register?'Crear cuenta ciudadana':'Iniciar sesión',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w800)),
       const SizedBox(height:10),
       Text(register?'Te enviaremos un correo de confirmación.':'Ingresa con tu correo y contraseña verificados.',style:const TextStyle(color:Colors.black54)),
       const SizedBox(height:18),
       Form(key:form,child:Column(children:[
         if(register)...[
           TextFormField(controller:name,decoration:const InputDecoration(labelText:'Nombre completo',prefixIcon:Icon(Icons.person),border:OutlineInputBorder()),
             validator:(v)=>(v?.trim().length??0)<3?'Ingresa tu nombre completo':null),const SizedBox(height:12)],
         TextFormField(controller:email,keyboardType:TextInputType.emailAddress,
           decoration:const InputDecoration(labelText:'Correo electrónico',prefixIcon:Icon(Icons.email_outlined),border:OutlineInputBorder()),
           validator:(v)=>!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim()??'')?'Correo inválido':null),
         const SizedBox(height:12),
         TextFormField(controller:password,obscureText:hidden,
           decoration:InputDecoration(labelText:'Contraseña',prefixIcon:const Icon(Icons.lock_outline),border:const OutlineInputBorder(),
             suffixIcon:IconButton(onPressed:()=>setState(()=>hidden=!hidden),icon:Icon(hidden?Icons.visibility:Icons.visibility_off))),
           validator:(v)=>(v?.length??0)<8?'Usa al menos ocho caracteres':null),
         const SizedBox(height:17),
         SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy?null:submit,
           icon:Icon(register?Icons.person_add:Icons.login),label:Padding(padding:const EdgeInsets.all(12),
           child:Text(busy?'Procesando...':register?'Crear cuenta':'Entrar')))),
         TextButton(onPressed:busy?null:()=>setState(()=>register=!register),
           child:Text(register?'Ya tengo una cuenta':'Registrarme como ciudadano')),
         if(!register)TextButton(onPressed:busy?null:recover,child:const Text('Olvidé mi contraseña')),
       ])),
       const SizedBox(height:14),
       const Text('El registro público crea ciudadanos. Las cuentas municipales y de administrador se habilitan en Supabase: los antiguos correos @demo.pe de v6 no funcionan aquí.',
         style:TextStyle(color:Colors.black54,fontSize:12)),
     ])))));
}
