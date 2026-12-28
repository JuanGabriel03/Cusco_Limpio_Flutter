import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'district_data.dart';

// Los proveedores gratuitos pueden no tener todas las calles; no fabricamos coordenadas.

/// Resultado de búsqueda geográfica; la posición se confirma en el mapa.
class AddressSuggestion {
  final String label;
  final double latitude,longitude;
  const AddressSuggestion(this.label,this.latitude,this.longitude);
}

String _normalizeText(String value)=>value.toLowerCase()
  .replaceAll('á','a').replaceAll('é','e').replaceAll('í','i')
  .replaceAll('ó','o').replaceAll('ú','u').replaceAll('ñ','n');

List<String> addressKeywords(String value) {
  final normalized=_normalizeText(value).replaceAll(RegExp(r'[^a-z0-9]+'),' ');
  const ignored={'calle','avenida','avenidas','av','jr','jiron','la','el','los','las',
    'de','del','en','cusco','cuzco','peru','municipalidad','distrito','carretera','sector'};
  return normalized.split(' ').where((x)=>x.length>=3&&!ignored.contains(x)).toSet().toList();
}

bool addressMatchesQuery(String query,String label) {
  final wanted=addressKeywords(query);
  if(wanted.isEmpty)return true;
  final normalized=_normalizeText(label);
  final hits=wanted.where((token)=>normalized.contains(token)).length;
  // Exigir los dos términos cuando se busca, por ejemplo, Velasco Astete.
  return hits >= (wanted.length>=2 ? 2 : 1);
}

/// Obtiene una referencia aproximada solo cuando el usuario utiliza el GPS.
/// Si falla el servicio, el formulario conserva las coordenadas seleccionadas.
Future<String?> reverseLookupAddress(double latitude,double longitude) async {
  final key=const String.fromEnvironment('GEOAPIFY_KEY');
  if(key.isNotEmpty){
    try{
      final uri=Uri.https('api.geoapify.com','/v1/geocode/reverse',{
        'lat':latitude.toString(),'lon':longitude.toString(),'type':'street',
        'lang':'es','apiKey':key,
      });
      final response=await http.get(uri).timeout(const Duration(seconds:5));
      if(response.statusCode==200){
        final json=jsonDecode(response.body) as Map<String,dynamic>;
        final features=json['features'] as List? ?? [];
        if(features.isNotEmpty && features.first is Map){
          final props=(features.first as Map)['properties'];
          if(props is Map){
            final street=(props['street']??props['address_line1']??'').toString().trim();
            if(street.isNotEmpty)return '$street, Cusco';
            final formatted=(props['formatted']??'').toString().trim();
            if(formatted.isNotEmpty)return formatted;
          }
        }
      }
    }catch(e){debugPrint('Geoapify reverse: $e');}
  }
  try{
    final uri=Uri.https('photon.komoot.io','/reverse',{
      'lat':latitude.toString(),'lon':longitude.toString(),'lang':'es','radius':'0.15',
    });
    final resp=await http.get(uri).timeout(const Duration(seconds:5));
    if(resp.statusCode==200){
      final json=jsonDecode(resp.body) as Map<String,dynamic>;
      final found=json['features'] as List? ?? [];
      if(found.isNotEmpty && found.first is Map){
        final props=(found.first as Map)['properties'];
        if(props is Map){
          final name=(props['street']??props['name']??'').toString().trim();
          if(name.isNotEmpty)return '$name, Cusco';
        }
      }
    }
  }catch(e){debugPrint('Photon reverse: $e');}
  return null;
}

/// Autocompletado centrado en Cusco con varias capas de fallback:
/// Geoapify (si hay API key) → Photon → búsqueda explícita Photon → referencias locales.
class AddressSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String district;
  final ValueChanged<AddressSuggestion> onSelect;
  const AddressSearchField({super.key,required this.controller,required this.district,required this.onSelect});
  @override State<AddressSearchField> createState()=>_AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  Timer? _debounce;
  List<AddressSuggestion> _suggestions=[];
  bool _searching=false;
  int _serial=0;
  static const _geoapifyKey=String.fromEnvironment('GEOAPIFY_KEY');
  bool _choosing=false;
  String? _message;

  @override void initState(){super.initState();widget.controller.addListener(_onTextChanged);}
  @override void didUpdateWidget(covariant AddressSearchField oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.controller!=widget.controller){
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    if(oldWidget.district!=widget.district){
      _debounce?.cancel();++_serial;
      _suggestions=[];_message=null;_searching=false;
      if(widget.controller.text.trim().length>=3){
        WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_onTextChanged();});
      }
    }
  }

  void _onTextChanged(){
    if(_choosing)return;
    _debounce?.cancel();
    final query=widget.controller.text.trim();
    final ticket=++_serial;
    if(query.length<3){setState((){_suggestions=[];_message=null;_searching=false;});return;}
    setState((){_searching=true;_message=null;});
    _debounce=Timer(const Duration(milliseconds:350),()=>_search(query,ticket));
  }

  String get _districtContext=>'${widget.district}, Cusco, Perú';

  Future<List<AddressSuggestion>> _photon(String query) async {
    // Photon funciona mejor con nombres de calles sin concatenar distrito.
    // Se filtra al área del Cusco para evitar coincidencias de otras ciudades.
    Future<List<AddressSuggestion>> request(String term) async {
      final uri=Uri.https('photon.komoot.io','/api/',{
        'q':term,'lat':'${districtByName(widget.district)?.lat??-13.525}',
        'lon':'${districtByName(widget.district)?.lng??-71.963}','lang':'es',
        'bbox':'-72.25,-13.75,-71.70,-13.30','limit':'8',
      });
      final response=await http.get(uri,headers:{
        'User-Agent':'CuscoLimpio/1.4 (búsqueda cartográfica Flutter)',
        'Accept-Language':'es',
      }).timeout(const Duration(seconds:6));
      if(response.statusCode!=200)throw Exception('Photon ${response.statusCode}');
      final json=jsonDecode(response.body) as Map<String,dynamic>;
      final found=<AddressSuggestion>[];
      for(final raw in (json['features'] as List? ?? [])){
        if(raw is! Map)continue;
        final point=raw['geometry'];final props=raw['properties'];
        if(point is! Map || props is! Map)continue;
        final coords=point['coordinates'];if(coords is! List || coords.length<2)continue;
        final lat=(coords[1] as num).toDouble(),lon=(coords[0] as num).toDouble();
        if(lat < -13.75 || lat > -13.30 || lon < -72.25 || lon > -71.70)continue;
        final tokens=<String>[for(final key in ['name','street','housenumber','district','city'])
          if((props[key]??'').toString().trim().isNotEmpty)(props[key]).toString().trim()];
        final label=tokens.toSet().join(', ');
        if(label.isNotEmpty && addressMatchesQuery(query,label))found.add(AddressSuggestion(label,lat,lon));
      }
      return found;
    }
    final direct=await request(query);
    if(direct.isNotEmpty)return direct;
    // Segundo intento sin prefijos que pueden reducir la coincidencia.
    final simpler=query.replaceFirst(RegExp(r'^(calle|avenida|av\.?|jr\.?|jirón|jiron)\s+',caseSensitive:false),'').trim();
    if(simpler!=query && simpler.isNotEmpty)return request(simpler);
    return direct;
  }

  Future<List<AddressSuggestion>> _geoapify(String query) async {
    final uri=Uri.https('api.geoapify.com','/v1/geocode/autocomplete',{
      'text':'$query, $_districtContext','filter':'rect:-72.25,-13.75,-71.70,-13.30',
      'bias':'proximity:-71.963,-13.525','limit':'8','lang':'es','apiKey':_geoapifyKey,
    });
    final response=await http.get(uri).timeout(const Duration(seconds:7));
    if(response.statusCode!=200)throw Exception('Geoapify ${response.statusCode}');
    final data=jsonDecode(response.body) as Map<String,dynamic>;
    return [for(final f in (data['features'] as List? ?? []))
      if(f is Map && f['properties'] is Map && f['geometry'] is Map && f['geometry']['coordinates'] is List &&
        addressMatchesQuery(query,(f['properties']['formatted']??f['properties']['name']??'').toString()))
        AddressSuggestion((f['properties']['formatted']??f['properties']['name']??'Lugar').toString(),
          (f['geometry']['coordinates'][1] as num).toDouble(),
          (f['geometry']['coordinates'][0] as num).toDouble())];
  }

  /// Petición estructurada solo cuando el usuario pulsa Buscar.
  /// Photon puede localizar calles incluso cuando la búsqueda libre falla.
  Future<List<AddressSuggestion>> _structuredPhoton(String query) async {
    final street=query.replaceFirst(RegExp(
      r'^(calle|avenida|av\.?|jr\.?|jirón|jiron)\s+',caseSensitive:false),'').trim();
    if(street.length<3)return [];
    final district=districtByName(widget.district);
    final uri=Uri.https('photon.komoot.io','/structured',{
      'street':street,'city':'Cusco','countrycode':'pe','lang':'es',
      'lat':'${district?.lat??-13.525}',
      'lon':'${district?.lng??-71.963}',
      'bbox':'-72.25,-13.75,-71.70,-13.30','limit':'8',
    });
    final response=await http.get(uri,headers:{
      'User-Agent':'CuscoLimpio/1.6 (consulta explicita de calles)',
      'Accept-Language':'es',
    }).timeout(const Duration(seconds:7));
    if(response.statusCode!=200)return [];
    final json=jsonDecode(response.body) as Map<String,dynamic>;
    final found=<AddressSuggestion>[];
    for(final raw in (json['features'] as List? ?? [])){
      if(raw is! Map)continue;
      final point=raw['geometry'];final props=raw['properties'];
      if(point is! Map || props is! Map)continue;
      final coords=point['coordinates'];if(coords is! List || coords.length<2)continue;
      final lat=(coords[1] as num).toDouble(),lon=(coords[0] as num).toDouble();
      if(lat < -13.75||lat > -13.30||lon < -72.25||lon > -71.70)continue;
      final label=<String>[for(final key in ['name','street','housenumber','district','city'])
        if((props[key]??'').toString().trim().isNotEmpty)props[key].toString().trim()]
        .toSet().join(', ');
      if(label.isNotEmpty&&addressMatchesQuery(query,label)){
        found.add(AddressSuggestion(label,lat,lon));
      }
    }
    return found;
  }

  // Búsqueda explícita con términos adicionales en Photon; no se usa
  // el servidor público Nominatim para autocompletar ni buscar en masa.
  Future<List<AddressSuggestion>> _manualPhoton(String query) async {
    try{
      final withoutPrefix=query.replaceFirst(RegExp(r'^(calle|avenida|av\.?|jiron|jirón|jr\.?)\s+',caseSensitive:false),'').trim();
      final results=await _photon(withoutPrefix.isEmpty?query:withoutPrefix);
      if(results.isNotEmpty)return results;
      final structured=await _structuredPhoton(query);
      if(structured.isNotEmpty)return structured;
      return await _photon('$query Cusco');
    }catch(e){debugPrint('Búsqueda adicional Photon: $e');return [];}
  }

  // Búsqueda específica de calles que existen en los datos viales de OSM.
  // Solo al pulsar la flecha; no se envían consultas a Overpass por cada letra.
  // Las coordenadas son el centro de un tramo de calle, no un número de puerta.
  Future<List<AddressSuggestion>> _streetInOsm(String query) async {
    final district=districtByName(widget.district);
    if(district==null)return [];
    final term=query.replaceFirst(RegExp(
      r'^(calle|avenida|av\.?|jr\.?|jiron|jirón|pasaje|psje\.?)\s+',
      caseSensitive:false),'').trim();
    if(term.length<4)return [];
    // Extraer caracteres comunes a nombres de calles; evita inyección de QL.
    final clean=term.replaceAll(RegExp(r'[^a-zA-ZáéíóúÁÉÍÓÚñÑ0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'),' ').trim();
    if(clean.length<4)return [];
    final expression=clean.split(' ').map(RegExp.escape).join('.*');
    final south=(district.lat-0.030).toStringAsFixed(5);
    final north=(district.lat+0.030).toStringAsFixed(5);
    final west=(district.lng-0.045).toStringAsFixed(5);
    final east=(district.lng+0.045).toStringAsFixed(5);
    final queryText='[out:json][timeout:8];way["highway"]["name"~"$expression",i]'
      '($south,$west,$north,$east);out center 20;';
    final response=await http.post(
      Uri.https('overpass.private.coffee','/api/interpreter'),
      headers:{'Content-Type':'application/x-www-form-urlencoded',
        'User-Agent':'CuscoLimpio/1.8 (búsqueda manual de calles OSM)'},
      body:{'data':queryText},
    ).timeout(const Duration(seconds:10));
    if(response.statusCode!=200)return [];
    final json=jsonDecode(response.body);
    if(json is! Map)return [];
    final rows=json['elements'];
    if(rows is! List)return [];
    final found=<AddressSuggestion>[];
    final names=<String>{};
    for(final raw in rows){
      if(raw is! Map)continue;
      final tags=raw['tags'],center=raw['center'];
      if(tags is! Map||center is! Map)continue;
      final name=(tags['name']??'').toString().trim();
      final lat=(center['lat'] as num?)?.toDouble();
      final lon=(center['lon'] as num?)?.toDouble();
      if(name.isEmpty||lat==null||lon==null)continue;
      if(!addressMatchesQuery(clean,name))continue;
      if(names.add(_normalizeText(name))){
        found.add(AddressSuggestion('Tramo de $name · ${widget.district} (confirma en el mapa)',lat,lon));
      }
      if(found.length>=5)break;
    }
    return found;
  }

  List<AddressSuggestion> _localFallback(String query) {
    // Solo se ofrecen lugares específicos con una coincidencia REAL.
    // Nunca sugerir el centro del distrito para cualquier calle desconocida.
    final q=_normalizeText(query).trim();
    final district=districtByName(widget.district);
    final results=<AddressSuggestion>[];
    final seen=<String>{};
    void add(String label,double lat,double lon,List<String> aliases){
      final matches=aliases.map(_normalizeText).any((term)=>
        q==term || (q.length>=5 && term.contains(q)));
      if(!matches)return;
      final key='${lat.toStringAsFixed(4)}:${lon.toStringAsFixed(4)}';
      if(seen.add(key))results.add(AddressSuggestion('$label (aproximado; confirma en el mapa)',lat,lon));
    }
    if(district!=null){
      add('Centro de ${district.name}',district.lat,district.lng,
        [district.name,'municipalidad ${district.name}','centro de ${district.name}']);
    }
    add('Plaza Santiago, Santiago',-13.5302,-71.9878,['plaza santiago']);
    add('Av. Velasco Astete, San Sebastián',-13.5298,-71.9403,['velasco astete','av velasco astete','avenida velasco astete']);
    add('Plaza San Sebastián',-13.5312,-71.9348,['plaza san sebastian']);
    add('Plaza Túpac Amaru, Wanchaq',-13.5237,-71.9672,['tupac amaru','plaza tupac amaru']);
    add('Plaza de Armas del Cusco',-13.5160,-71.9787,['plaza de armas','plaza de armas cusco']);
    add('Aeropuerto Velasco Astete',-13.5357,-71.9388,['aeropuerto cusco','aeropuerto velasco astete']);
    return results.take(5).toList();
  }

  Future<void> _search(String query,int ticket,{bool manual=false}) async {
    final trimmed=query.trim();
    if(trimmed.length<3)return;
    if(manual){_debounce?.cancel();setState((){_searching=true;_message=null;});}
    try {
      List<AddressSuggestion> found=[];
      if(_geoapifyKey.isNotEmpty){
        try{found=await _geoapify(trimmed);}catch(e){debugPrint('Geoapify: $e');}
      }
      if(found.isEmpty){try{found=await _photon(trimmed);}catch(e){debugPrint('Photon: $e');}}
      if(found.isEmpty && manual){try{found=await _manualPhoton(trimmed);}catch(e){debugPrint('Photon adicional: $e');}}
      if(found.isEmpty && manual){try{found=await _streetInOsm(trimmed);}catch(e){debugPrint('Vías OSM: $e');}}
      if(found.isEmpty){found=_localFallback(trimmed);}
      if(!mounted || ticket!=_serial)return;
      setState((){
        _searching=false;
        _suggestions=found;
        _message=found.isEmpty
          ?'Sin coincidencia exacta. Pulsa la flecha para buscar más o marca el lugar en el mapa.'
          :null;
      });
    }catch(_){
      if(!mounted || ticket!=_serial)return;
      final fallback=_localFallback(trimmed);
      setState((){
        _searching=false;
        _suggestions=fallback;
        _message=fallback.isEmpty
          ?'El buscador está temporalmente sin respuesta. Marca la ubicación en el mapa.'
          :null;
      });
    }
  }

  @override void dispose(){_debounce?.cancel();widget.controller.removeListener(_onTextChanged);super.dispose();}

  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    TextFormField(controller:widget.controller,
      decoration:InputDecoration(labelText:'Buscar dirección, lugar o referencia',
        hintText:'Ej.: Plaza Santiago, Av. Velasco Astete, Huancaro',
        prefixIcon:const Icon(Icons.search),
        suffixIcon:_searching
          ?const Padding(padding:EdgeInsets.all(14),child:SizedBox(height:17,width:17,child:CircularProgressIndicator(strokeWidth:2)))
          :IconButton(tooltip:'Buscar dirección',icon:const Icon(Icons.arrow_forward_rounded),onPressed:(){final q=widget.controller.text.trim();_search(q,++_serial,manual:true);}),
        border:const OutlineInputBorder()),
      validator:(value)=>(value?.trim().isEmpty??true)?'Escribe una dirección o referencia':null),
    if(_suggestions.isNotEmpty)Card(margin:const EdgeInsets.only(top:6),child:Column(children:[
      for(final suggestion in _suggestions)ListTile(dense:true,
        leading:const Icon(Icons.place_outlined,color:Color(0xFF176B52)),
        title:Text(suggestion.label,maxLines:2,overflow:TextOverflow.ellipsis),
        onTap:(){
          _debounce?.cancel();++_serial;
          _choosing=true;
          widget.controller.text=suggestion.label;
          _choosing=false;
          FocusScope.of(context).unfocus();
          setState((){_suggestions=[];_message=null;_searching=false;});
          widget.onSelect(suggestion);
        }),
    ])),
    if(_message!=null)Padding(padding:const EdgeInsets.only(top:6),child:Text(_message!,style:Theme.of(context).textTheme.bodySmall)),
    const Padding(padding:EdgeInsets.only(top:5),child:Text('Elige una sugerencia o pulsa la flecha para buscar. Luego confirma o ajusta el punto en el mapa.',style:TextStyle(fontSize:12))),
  ]);
}
