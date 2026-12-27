import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart' show FilteringTextInputFormatter, LengthLimitingTextInputFormatter, Uint8List;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../elements/property_map_picker.dart';
import '../elements/property_location_map.dart';
import '../services/api_urls.dart';

/// Matches the current Next.js PropertyCompose API contract, not the legacy mobile form.
class PropertyComposeScreen extends StatefulWidget {
  final String token;
  final Map<String, dynamic> group;
  final Map<String, dynamic>? editing;
  const PropertyComposeScreen({super.key, required this.token, required this.group, this.editing});
  @override
  State<PropertyComposeScreen> createState() => _PropertyComposeScreenState();
}
class _PropertyComposeScreenState extends State<PropertyComposeScreen> {
  final fields = <String, TextEditingController>{};
  final photos = <XFile>[];
  final photoBytes = <XFile, Uint8List>{};
  final photoSizes = <XFile, int>{};
  static const maxPhotos = 5;
  static const maxPhotoBytes = 5 * 1024 * 1024;
  static const maxTotalBytes = 15 * 1024 * 1024;
  static const propertyTypes = {'apartment':'Apartment','villa':'Villa','plot':'Plot','commercial':'Commercial'};
  static const transactions = {'buy':'Buy','rent':'Rent','lease':'Lease'};
  static const propertyIcons = {'apartment':Icons.apartment_outlined,'villa':Icons.villa_outlined,'plot':Icons.landscape_outlined,'commercial':Icons.storefront_outlined};
  String? locationNotice;
  String? autoTitle;
  final form = GlobalKey<FormState>();
  final selections = <String, Map<String, dynamic>>{};
  final options = <String, String>{};
  List<dynamic> savedPhotos = [];
  static const stepCount = 5;
  int step = 0;
  bool busy = false;
  String? error;
  String unit = 'lakh';
  LatLng? pin;
  bool get editing => widget.editing != null;
  bool get residential => ['apartment','villa'].contains(options['property_type']);
  bool get building => options['property_type'] != 'plot';
  String get transaction => options['transaction_type'] ?? 'buy';
  String get priceType => transaction == 'buy' ? 'Total' : transaction == 'rent' ? 'Monthly' : options['price_type'] ?? 'Monthly';
  double get multiplier => unit == 'lakh' ? 100000 : 10000000;
  TextEditingController field(String key) => fields.putIfAbsent(key, () => TextEditingController());
  @override
  void initState() {
    super.initState();
    final p = widget.editing ?? {};
    for (final key in ['title','description','address','pincode','bedrooms','bathrooms','kitchens','balconies','area','floor_number','total_floors','manual_locality_name']) {
      field(key).text = p[key]?.toString() ?? '';
    }
    for (final key in ['price','price_max']) {
      final n = double.tryParse(p[key]?.toString() ?? '');
      if (n != null) field(key).text = (n / multiplier).toString();
    }
    for (final key in ['transaction_type','property_type','price_type','area_type','furnishing','possession','rera_status']) {
      if (p[key] != null) options[key] = p[key].toString();
    }
    options.putIfAbsent('transaction_type', () => p['price_type'] == 'Monthly' ? 'rent' : 'buy');
    if(!['Sq.Ft','Sq.M','Acres'].contains(options['area_type'])) options['area_type']='Sq.Ft';
    if(!['Total','Monthly'].contains(options['price_type'])) options['price_type']='Monthly';
    for (final key in ['state','district','city','locality']) {
      if (p[key] is Map) selections[key] = Map<String,dynamic>.from(p[key] as Map);
    }
    pin=PropertyLocationData.parsePin(p['latitude'],p['longitude']);
    setSavedPhotos(p);
  }
  @override
  void dispose() { for (final c in fields.values) { c.dispose(); } super.dispose(); }
  Map<String,String> get headers => {'Authorization':'Bearer ${widget.token}','Accept':'application/json','Content-Type':'application/json'};
  Future<dynamic> request(String path, {Map<String,dynamic>? data}) async {
    final uri = Uri.parse('${ApiUrls.baseUrl}/$path');
    final response = await (data == null ? http.get(uri,headers:headers) : http.post(uri,headers:headers,body:jsonEncode(data))).timeout(const Duration(seconds:30));
    final decoded = jsonDecode(response.body);
    if (response.statusCode >= 300) throw _ListingError(decoded);
    return decoded;
  }
  Future<void> choosePlace(String kind, String path, {String? createPath}) async {
    final result = await showDialog<Map<String,dynamic>>(context:context,builder: (_) => _PlaceDialog(
      kind:kind, load:(query) async {
        final separator = path.contains('?') ? '&' : '?';
        final raw = await request('$path$separator${kind == 'locality' ? 'q' : 'search'}=${Uri.encodeQueryComponent(query)}');
        final rows = raw is Map ? raw['data'] : raw;
        return rows is List ? rows.whereType<Map>().map((r)=>Map<String,dynamic>.from(r)).toList() : <Map<String,dynamic>>[];
      }, create:createPath == null ? null : (name,type) async {
        final raw = await request(createPath,data:{'name':name,if(kind != 'district') 'place_type':type});
        return Map<String,dynamic>.from(raw['data'] as Map);
      }));
    if (!mounted || result == null) return;
    setState(() {
      selections[kind] = result;
      final order = ['state','district','city','locality'];
      for (final key in order.skip(order.indexOf(kind)+1)) { selections.remove(key); }
      field('manual_locality_name').clear();
      if (pin != null) locationNotice = 'Map pin selected. Review the selected location and address.';
    });
  }
  Widget place(String label, String kind, String path, {String? createPath}) => Padding(
    padding: EdgeInsets.zero,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      onPressed: busy ? null : () => choosePlace(kind, path, createPath: createPath),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 3),
          Text(selections[kind]?['name']?.toString() ?? 'Select', style: Theme.of(context).textTheme.bodyLarge),
        ])),
        if (kind == 'locality' && selections.containsKey(kind)) IconButton(tooltip: 'Clear locality', onPressed: busy ? null : () => setState(() => selections.remove(kind)), icon: const Icon(Icons.close, size: 20)),
        const Icon(Icons.expand_more),
      ]),
    ),
  );
  Widget formLabel(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
  );

  InputDecoration fieldDecoration({String? hint}) {
    final c=Theme.of(context).colorScheme;
    return InputDecoration(
      hintText:hint, filled:true, fillColor:c.surfaceContainerLowest,
      contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:17),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:c.outlineVariant)),
      counterText:'',
    );
  }

  Widget input(String key,String label,{bool requiredField=false,bool number=false,int? max,int? min,int lines=1,int? limit,String? hint}) =>
    Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      formLabel(label),
      Semantics(label:label,child:TextFormField(controller:field(key), enabled:!busy, maxLines:lines,maxLength:limit,
        keyboardType:key=='pincode'?TextInputType.number:number?TextInputType.numberWithOptions(decimal:min==null&&max==null):TextInputType.text,
        inputFormatters:key=='pincode'||(number&&(min!=null||max!=null))?[FilteringTextInputFormatter.digitsOnly]:null,
        onChanged: (_) => setState(() {}),
        decoration:fieldDecoration(hint:hint),
        validator:(value) {
          final v=value?.trim()??'';
          if(v.isEmpty) return requiredField?'Required':null;
          if(limit!=null&&v.length>limit)return 'Use at most $limit characters';
          if(number){final n = max != null || min != null ? int.tryParse(v) : double.tryParse(v); if(n==null||!n.isFinite||n< (min??0)||(max!=null&&n>max)) return 'Enter a valid number';}
          if(key=='pincode'&&!RegExp(r'^\d{6}$').hasMatch(v))return 'Enter a 6-digit PIN code';
          return null;
        })),
    ]);

  Widget choice(String key,String label,Map<String,String> values,{bool optional=false}) =>
    Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      formLabel(label),
      DropdownButtonFormField<String>(
        initialValue:values.containsKey(options[key])?options[key]:(optional?'':null),isExpanded:true,
        decoration:fieldDecoration(),
        items:[if(optional) const DropdownMenuItem(value:'',child:Text('Not specified')), ...values.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value)))],
        onChanged:busy?null:(value)=>setState(()=>options[key]=value??''),
        validator: (value)=>!optional&&(value==null||value.isEmpty)?'Select $label':null),
    ]);

  Widget transactionChoices() {
    final c=Theme.of(context).colorScheme;
    const icons={'buy':Icons.home_outlined,'rent':Icons.key_outlined,'lease':Icons.event_note_outlined};
    return Row(children:transactions.entries.map((e){
      final selected=transaction==e.key;
      return Expanded(child:Padding(padding:EdgeInsets.only(right:e.key=='lease'?0:8),child:Semantics(
        selected:selected,button:true,child:InkWell(
          onTap:busy?null:()=>setState(()=>options['transaction_type']=e.key),borderRadius:BorderRadius.circular(14),
          child:Container(height:78,decoration:BoxDecoration(color:selected?c.primaryContainer:c.surfaceContainerLowest,
            borderRadius:BorderRadius.circular(14),border:Border.all(color:selected?c.primary:c.outlineVariant,width:selected?1.5:1)),
            child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              Icon(icons[e.key],color:selected?c.onPrimaryContainer:c.onSurfaceVariant,size:24),
              const SizedBox(height:8),Text(e.value,style:TextStyle(color:selected?c.onPrimaryContainer:c.onSurface,fontWeight:FontWeight.w700)),
            ])),
        ))));
    }).toList());
  }

  // Narrow phones use full-width fields; tablets can show a balanced pair.
  Widget pair(Widget a,Widget b)=>LayoutBuilder(builder:(context,box)=>box.maxWidth<440
    ? Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[a,const SizedBox(height:18),b])
    : Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:a),const SizedBox(width:16),Expanded(child:b)]));

  List<Map<String,dynamic>> rows(dynamic raw) {
    final list = raw is Map ? raw['data'] : raw;
    return list is List ? list.whereType<Map>().map((r) => Map<String,dynamic>.from(r)).toList() : [];
  }
  String normalize(dynamic value) => (value?.toString() ?? '').toLowerCase().trim().replaceAll(RegExp(r'\s+(district|division|taluka)$'), '').replaceAll(RegExp(r'\s+'), ' ');
  Map<String,dynamic>? match(List<Map<String,dynamic>> items, dynamic name) {
    final n = normalize(name);
    if (n.isEmpty) return null;
    for (final item in items) { if (normalize(item['name']) == n) return item; }
    return null;
  }
  Future<void> mapPick() async {
    final query = [field('address').text, selections['city']?['name'], selections['district']?['name'], selections['state']?['name']].where((v) => v != null && v.toString().trim().isNotEmpty).join(', ');
    final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyMapPicker(
      initialSearchQuery: query.isEmpty ? null : query, address: field('address').text, initialPin: pin)));
    if (!mounted || result == null) return;
    final selected=result['latlng'];
    if(selected is! LatLng || PropertyLocationData.parsePin(selected.latitude,selected.longitude)==null) return;
    final details = result['details'];
    setState(() {
      pin = selected;
      if (result['address'] != 'Location Picked' && (result['address']?.toString().isNotEmpty ?? false)) {
        field('address').text = result['address'].toString();
      }
      locationNotice = 'Pin selected. Review the address and location fields.';
      if (details is Map) {
        final code = details['postcode']?.toString() ?? '';
        if (RegExp(r'^\d{6}$').hasMatch(code)) field('pincode').text = code;
        busy = true;
      }
    });
    if (details is! Map) return;
    try {
      final state = match(rows(await request('states')), details['state']);
      final district = state == null ? null : match(rows(await request('states/${state['id']}/districts')), details['state_district'] ?? details['county'] ?? details['district']);
      Map<String,dynamic>? city, locality;
      if (district != null) {
        for (final name in [details['city'], details['town'], details['municipality'], details['village']]) {
          if (name == null || name.toString().isEmpty) continue;
          city = match(rows(await request('locations/districts/${district['id']}/cities?search=${Uri.encodeQueryComponent(name.toString())}')), name);
          if (city != null) break;
        }
      }
      final localityName = details['suburb'] ?? details['neighbourhood'] ?? details['village'] ?? details['quarter'];
      if (city != null && localityName != null && normalize(localityName) != normalize(city['name'])) {
        locality = match(rows(await request('cities/${city['id']}/localities/search?q=${Uri.encodeQueryComponent(localityName.toString())}')), localityName);
      }
      if (!mounted) return;
      setState(() {
        selections.clear();
        if (state != null) selections['state'] = state;
        if (district != null) selections['district'] = district;
        if (city != null) selections['city'] = city;
        if (locality != null) selections['locality'] = locality;
        field('manual_locality_name').text = city != null && locality == null && localityName != null && normalize(localityName) != normalize(city['name']) ? localityName.toString() : '';
        locationNotice = state != null && district != null && city != null
            ? 'Location filled from map. Review before posting.'
            : 'Address detected. Select or add any missing state, district or city.';
      });
    } catch (_) {
      if (mounted) setState(() => locationNotice = 'Pin selected. Location lookup failed; select the location manually.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  double? rupees(String key) {
    final n = double.tryParse(field(key).text.trim());
    if (n == null || !n.isFinite) return null;
    final amount = n * multiplier;
    if (!amount.isFinite || amount.abs() > 9999999999999.99) return null;
    return (amount * 100).round() / 100;
  }
  String? validateStep() {
    if(step==0 && !propertyTypes.containsKey(options['property_type'])) return 'Select a property type.';
    if(step==1) {
      if(!['state','district','city'].every((key)=>selections[key]?['id']!=null)) return 'Select state, district and city / taluka.';
    }
    if(step==2) {
      final low=rupees('price'), high=rupees('price_max');
      if(low==null||low<0) return 'Enter a valid minimum price.';
      if(field('price_max').text.trim().isNotEmpty&&(high==null||high<low)) return 'Maximum price must be at least the minimum price.';
    }
    if(step==3) {
      final floor=int.tryParse(field('floor_number').text), total=int.tryParse(field('total_floors').text);
      if(building&&floor!=null&&total!=null&&floor>total)return 'Floor cannot exceed total floors.';
    }
    return null;
  }
  Future<void> next() async {
    if(busy)return;
    if(!(form.currentState?.validate()??false))return;
    final issue=validateStep();
    if(issue!=null){setState(()=>error=issue);return;}
    if(step<stepCount-1){
      setState((){
        error=null;step++;
        if(step==stepCount-1&&(field('title').text.isEmpty||field('title').text==autoTitle)){
          final b=int.tryParse(field('bedrooms').text)??0;
          autoTitle='${residential&&b>0?'$b BHK ':''}${propertyTypes[options['property_type']]} in ${selections['city']?['name']}';
          field('title').text=autoTitle!;
        }
      });
      return;
    }
    if(editing && photos.isNotEmpty){setState(()=>error='Upload or remove selected photos before saving.');return;}
    setState((){busy=true;error=null;});
    try {
      final data=<String,dynamic>{
        'transaction_type':transaction,'property_type':options['property_type'],'price_type':priceType,
        'price':rupees('price'),'price_max':rupees('price_max'),
        for(final k in ['title','description','address','pincode']) k:field(k).text.trim(),
        'area':int.tryParse(field('area').text),'area_type':options['area_type'],
        'latitude':pin?.latitude,'longitude':pin?.longitude,
        for(final k in ['bedrooms','bathrooms','kitchens','balconies','floor_number','total_floors']) k:building&&(k!='bedrooms'||residential)?int.tryParse(field(k).text):null,
        'furnishing':building?options['furnishing']:null,'possession':options['possession'],'rera_status':options['rera_status'],
        'is_mobile':true,
      };
      final ids={'state_id':'states_id','district_id':'districts_id','city_id':'cities_or_talukas_id','locality_id':'localities_id'};
      for(final e in ids.entries){data[editing?e.value:e.key]=selections[e.key.replaceAll('_id','')]?['id'];}
      dynamic saved;
      if(editing){
        data['manual_locality_name']=selections['locality']!=null ? null : field('manual_locality_name').text.trim();
        for(final k in data.keys.toList()){if(data[k]=='')data[k]=null;}
        saved=await request('properties/update/${widget.editing!['id']}',data:data);
      } else {
        data['spotthreesixtygroup_id']=widget.group['id'];
        if (selections['locality']==null) data['locality_name']=field('manual_locality_name').text.trim();
        data['is_mobile']='1';
        saved=await upload('property/add',data,photos);
      }
      if(!mounted)return;
      final message=saved is Map?saved['message']?.toString():null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message??'Property saved.')));
      Navigator.pop(context,true);
    }catch(e){if(mounted)setState((){error=e.toString().replaceFirst('Exception: ','');if(e is _ListingError&&e.step!=null)step=e.step!;});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<dynamic> upload(String path,Map<String,dynamic> data,List<XFile> files) async {
    final req=http.MultipartRequest('POST',Uri.parse('${ApiUrls.baseUrl}/$path'));
    req.headers.addAll({'Authorization':'Bearer ${widget.token}','Accept':'application/json'});
    data.forEach((k,v){if(v!=null&&v!='')req.fields[k]=v.toString();});
    for(final photo in files){req.files.add(http.MultipartFile.fromBytes('property_images[]',photoBytes[photo]??await photo.readAsBytes(),filename:photo.name));}
    final res=await http.Response.fromStream(await req.send().timeout(const Duration(seconds:60))).timeout(const Duration(seconds:60));
    final payload=jsonDecode(res.body);
    if(res.statusCode>=300) throw _ListingError(payload);
    return payload;
  }
  void setSavedPhotos(Map p) {
    final raw = p['image_moderation'];
    final moderation = raw is List ? raw.whereType<Map>().map((r)=>Map<String,dynamic>.from(r)).toList() : <Map<String,dynamic>>[];
    final legacy = p['property_images'] is List ? p['property_images'] as List : [];
    savedPhotos = [...legacy.where((url)=>!moderation.any((r)=>r['url']==url)), ...moderation];
  }
  Future<void> pickPhotos() async {
    try {
      final picked=await ImagePicker().pickMultiImage();
      if(!mounted || picked.isEmpty)return;
      final all = [...photos];
      final bytes = <XFile, Uint8List>{};
      final sizes = <XFile,int>{};
      for(final photo in picked) {
        final size=await photo.length();
        if(!RegExp(r'\.(jpe?g|png|webp)$',caseSensitive:false).hasMatch(photo.name))throw Exception('Choose JPEG, PNG or WebP images only.');
        if(size>maxPhotoBytes)throw Exception('Photos must be 5 MB or less.');
        if(all.any((old)=>old.name==photo.name&&(photoSizes[old]??sizes[old])==size))continue;
        all.add(photo);sizes[photo]=size;
      }
      if(all.length+savedPhotos.length>maxPhotos||all.fold<int>(0,(sum,p)=>sum+(photoSizes[p]??sizes[p]??0))>maxTotalBytes)throw Exception('Choose up to 5 photos, 5 MB each and 15 MB total.');
      for(final p in sizes.keys){bytes[p]=await p.readAsBytes();}
      if(!mounted)return;
      setState((){photos..clear()..addAll(all);photoBytes.addAll(bytes);photoSizes.addAll(sizes);error=null;});
    }catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));}
  }
  void removePhoto(XFile p) => setState(() {photos.remove(p);photoBytes.remove(p);photoSizes.remove(p);});
  Future<void> uploadSelected() async {
    if (photos.isEmpty || busy) return;
    setState(()=>busy=true);
    try {
      await upload('properties/add-images/${widget.editing!['id']}',{},photos);
      // Upload succeeded; don't resend if refreshing media fails.
      if (!mounted) return;
      setState((){photos.clear();photoBytes.clear();photoSizes.clear();error=null;});
      final raw=await request('properties/${widget.editing!['id']}');
      if(mounted)setState(()=>setSavedPhotos(raw['data'] as Map));
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> removeSaved(dynamic value) async {
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Remove photo?'),content:const Text('This change saves immediately.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Remove'))]));
    if(ok!=true||!mounted)return;
    setState(()=>busy=true);
    try{
      await request('properties/remove-image/${widget.editing!['id']}',data:value is Map&&value['id']!=null?{'image_id':value['id']}:{'image_url':value is Map?value['url']:value});
      if(mounted)setState(()=>savedPhotos.remove(value));
    }
    catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }

  Widget section(String label, IconData icon, List<Widget> content, {String? subtitle}) {
    final c=Theme.of(context).colorScheme;
    return Card(
      margin:EdgeInsets.zero,elevation:0,
      color:c.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:c.outlineVariant)),
      child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,spacing:16,children:[
        Row(children:[Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(11)),child:Icon(icon,color:c.onPrimaryContainer,size:21)),
          const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700)),if(subtitle!=null)Text(subtitle,style:Theme.of(context).textTheme.bodySmall?.copyWith(color:c.onSurfaceVariant))]))]),
        ...content,
      ])),
    );
  }
  Widget typeGrid(){
    final c=Theme.of(context).colorScheme;
    return LayoutBuilder(builder:(context,box)=>Wrap(spacing:12,runSpacing:12,children:propertyTypes.entries.map((e){
      final selected=options['property_type']==e.key;
      return SizedBox(width:(box.maxWidth-12)/2,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:busy?null:()=>setState(()=>options['property_type']=e.key),
        child:Container(height:108,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:selected?c.primaryContainer:c.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:selected?c.primary:c.outlineVariant,width:selected?1.5:1)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[Icon(propertyIcons[e.key],size:28,color:selected?c.onPrimaryContainer:c.onSurfaceVariant),const Spacer(),if(selected)Icon(Icons.check_circle,color:c.primary,size:20)]),
            const Spacer(),Text(e.value,style:TextStyle(fontWeight:FontWeight.w700,color:selected?c.onPrimaryContainer:c.onSurface)),
          ]))));
    }).toList()));
  }
  Widget counter(String key,String label){
    final number=int.tryParse(field(key).text);
    final theme=Theme.of(context);
    void change(int delta){setState(()=>field(key).text=((number??0)+delta).clamp(0,100).toString());}
    final controls=Row(mainAxisSize:MainAxisSize.min,children:[
      IconButton.outlined(onPressed:busy||number==null||number==0?null:()=>change(-1),icon:const Icon(Icons.remove,size:18),tooltip:'Decrease $label'),
      SizedBox(width:52,child:TextFormField(controller:field(key),enabled:!busy,textAlign:TextAlign.center,keyboardType:TextInputType.number,
        inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(3)],
        decoration:const InputDecoration(hintText:'—',border:InputBorder.none,contentPadding:EdgeInsets.symmetric(vertical:8)),
        onChanged:(_)=>setState((){}),validator:(v){if(v==null||v.isEmpty)return null;final n=int.tryParse(v);return n==null||n>100?'0–100':null;})),
      IconButton.outlined(onPressed:busy||(number??0)>=100?null:()=>change(1),icon:const Icon(Icons.add,size:18),tooltip:'Increase $label'),
    ]);
    final caption=Text(label,style:theme.textTheme.bodyMedium?.copyWith(fontWeight:FontWeight.w700));
    return Container(padding:const EdgeInsets.symmetric(vertical:12,horizontal:14),
      decoration:BoxDecoration(border:Border.all(color:theme.colorScheme.outlineVariant),borderRadius:BorderRadius.circular(14)),
      child:LayoutBuilder(builder:(context,box)=>box.maxWidth<240
        ? Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[caption,const SizedBox(height:6),Align(alignment:Alignment.centerRight,child:controls)])
        : Row(children:[Expanded(child:caption),controls])),
    );
  }
  Widget budget(){
    final low=math.max(0.0,rupees('price')??0.0).toDouble();
    final high=rupees('price_max');
    final base=transaction=='buy'?20000000.0:1000000.0;
    final cap=math.max(base,math.max(low,high??0)).toDouble();
    final start=low.clamp(0.0,cap).toDouble(),end=(high??cap).clamp(start,cap).toDouble();
    String label(double n)=>n>=10000000?'₹${(n/10000000).toStringAsFixed(2)} Cr':n>=100000?'₹${(n/100000).toStringAsFixed(2)} L':'₹${n.round()}';
    String from(double n)=>(n/multiplier).toStringAsFixed(9).replaceFirst(RegExp(r'\.?0+$'),'');
    return section('Asking price / budget',Icons.currency_rupee,[
      Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[const Text('Price unit'),SegmentedButton<String>(segments:const [ButtonSegment(value:'lakh',label:Text('₹ Lakh')),ButtonSegment(value:'crore',label:Text('₹ Cr'))],selected:{unit},showSelectedIcon:false,onSelectionChanged:busy?null:(v){setState((){final old=multiplier;unit=v.first;for(final k in ['price','price_max']){final n=double.tryParse(field(k).text);if(n!=null&&n.isFinite)field(k).text=(n*old/multiplier).toString();}});})]),
      pair(input('price','Minimum price *',number:true,requiredField:true,hint:unit=='lakh'?'45':'0.45'),input('price_max','Maximum price',number:true,hint:unit=='lakh'?'60':'0.60')),
      RangeSlider(values:RangeValues(start,end),max:cap,labels:RangeLabels(label(start),label(end)),onChanged:busy?null:(v)=>setState((){field('price').text=from(v.start).isEmpty?'0':from(v.start);field('price_max').text=from(v.end).isEmpty?'0':from(v.end);})),
      Wrap(spacing:16,runSpacing:8,children:[Text('From: ${label(start)}'),Text(high==null?'Fixed price / no maximum':'Up to: ${label(end)}')]),
      Text('Leave maximum blank for a fixed asking price.',style:Theme.of(context).textTheme.bodySmall),
      if(transaction=='lease')... [choice('price_type','Lease payment basis',{'Monthly':'Monthly','Total':'Total amount'})],
    ]);
  }
  Widget savedImage(dynamic value){
    final url=value is Map?value['url']:value;
    Uri? uri;
    try {if(url is String){final resolved=Uri.parse(ApiUrls.domainbaseUrl).resolve(url);if(ApiUrls.allowsMedia(resolved))uri=resolved;}}catch(_){}
    return Stack(children:[
      ClipRRect(borderRadius:BorderRadius.circular(12),child:uri==null?Container(height:100,width:100,color:Theme.of(context).colorScheme.surfaceContainerHighest,child:const Icon(Icons.image_outlined)):Image.network(uri.toString(),width:100,height:100,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(width:100,height:100,child:Icon(Icons.broken_image_outlined)))),
      if(value is Map&&value['status']!=null)Positioned(bottom:3,left:3,right:3,child:Container(color:Colors.black54,padding:const EdgeInsets.all(3),child:Text(value['status'].toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10)))),
      Positioned(top:0,right:0,child:IconButton.filledTonal(tooltip:'Remove saved photo',onPressed:busy?null:()=>removeSaved(value),icon:const Icon(Icons.close,size:16))),
    ]);
  }
  Widget preview(){
    final c=Theme.of(context).colorScheme;
    final placeName=[selections['locality']?['name']??field('manual_locality_name').text,selections['city']?['name'],selections['district']?['name']].where((v)=>v!=null&&v.toString().isNotEmpty).join(', ');
    return section('Listing preview',Icons.visibility_outlined,[
      if(photos.isNotEmpty&&photoBytes[photos.first]!=null)ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(photoBytes[photos.first]!,height:150,fit:BoxFit.cover)),
      if(photos.isEmpty)Container(height:100,decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(12)),child:Icon(propertyIcons[options['property_type']]??Icons.home_outlined,size:40,color:c.onPrimaryContainer)),
      const SizedBox(height:12),
      Text('${propertyTypes[options['property_type']]??'Property'} · ${transactions[transaction]}',style:TextStyle(color:c.primary,fontWeight:FontWeight.w700)),
      const SizedBox(height:6),
      Text('₹${field('price').text} $unit${field('price_max').text.isEmpty?'':' – ₹${field('price_max').text} $unit'}${priceType=='Monthly'?' / month':''}',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
      Text(field('title').text.isEmpty?'Property title':field('title').text,style:Theme.of(context).textTheme.titleMedium),
      if(placeName.isNotEmpty)Text(placeName,style:TextStyle(color:c.onSurfaceVariant)),
      if(field('area').text.isNotEmpty)Text('${field('area').text} ${options['area_type']}'),
      if(residential&&field('bedrooms').text.isNotEmpty)Text('${field('bedrooms').text} BHK'),
      if(field('description').text.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(field('description').text,maxLines:3,overflow:TextOverflow.ellipsis)),
    ]);
  }
  List<Widget> page(){
    if(step==0) { return [
      section('Transaction type *',Icons.swap_horiz,[transactionChoices()]),
      section('Property type *',Icons.home_work_outlined,[typeGrid()]),
    ]; }
    if(step==1) { return [
      section('Location',Icons.location_on_outlined,[
        Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Theme.of(context).colorScheme.primaryContainer,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[const Icon(Icons.map_outlined,size:30),const SizedBox(width:10),Expanded(child:Text(pin==null?'Choose a map pin':'Map pin selected',style:const TextStyle(fontWeight:FontWeight.w700))),if(pin!=null)IconButton(tooltip:'Remove pin',onPressed:busy?null:()=>setState((){pin=null;locationNotice=null;}),icon:const Icon(Icons.close))]),
          if(pin!=null)Text('${pin!.latitude.toStringAsFixed(5)}, ${pin!.longitude.toStringAsFixed(5)}')
          else const Padding(padding:EdgeInsets.only(top:8),child:Text('Without a pin, the listing will show the address only.')),
          OutlinedButton.icon(onPressed:busy?null:mapPick,icon:const Icon(Icons.pin_drop_outlined),label:Text(pin==null?'Select on map':'Change pin')),
        ])),
        if(locationNotice!=null)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(locationNotice!,style:Theme.of(context).textTheme.bodySmall)),
        place('State *','state','states'),
        if(selections['state']!=null)place('District *','district','states/${selections['state']!['id']}/districts',createPath:'states/${selections['state']!['id']}/districts'),
        if(selections['district']!=null)place('City / Taluka *','city','locations/districts/${selections['district']!['id']}/cities',createPath:'districts/${selections['district']!['id']}/cities'),
        if(selections['city']!=null)...[
          place('Village / Locality','locality','cities/${selections['city']!['id']}/localities/search',createPath:'cities/${selections['city']!['id']}/localities'),
          if(selections['locality']==null)input('manual_locality_name','Locality name (optional)',limit:180,hint:'If not listed above'),
        ],
        input('address','Full address',limit:255,hint:'Building, street and landmark'),input('pincode','PIN code',limit:6,hint:'440001'),
      ],subtitle:'Map pin and editable address'),
    ]; }
    if(step==2) { return [budget()]; }
    if(step==3) { return [
      section('Property specifications',Icons.straighten,[
        if(residential)...[
          const Text('Configuration (BHK)',style:TextStyle(fontWeight:FontWeight.w600)),
          Wrap(spacing:10,runSpacing:8,children:[1,2,3,4].map((n)=>ChoiceChip(label:Text(n==4?'4+':'$n'),selected:n==4?(int.tryParse(field('bedrooms').text)??0)>=4:field('bedrooms').text=='$n',onSelected:busy?null:(_)=>setState(()=>field('bedrooms').text=n==4?math.max(4,int.tryParse(field('bedrooms').text)??4).toString():'$n'))).toList()),
          counter('bedrooms','Bedrooms'),
        ],
        if(building)...[counter('bathrooms','Bathrooms'),counter('kitchens','Kitchens'),counter('balconies','Balconies')],
        const SizedBox(height:10),
        pair(input('area','Area',number:true,min:0,hint:'1200'),choice('area_type','Area unit',{'Sq.Ft':'Sq.Ft','Sq.M':'Sq.M','Acres':'Acres'})),
      ],subtitle:'Optional room counts and area'),
      section('Additional details',Icons.fact_check_outlined,[
        if(building)...[pair(input('floor_number','Floor (0 = ground)',number:true,min:0,max:200),input('total_floors','Total floors',number:true,min:1,max:200)),choice('furnishing','Furnishing',{'unfurnished':'Unfurnished','semi_furnished':'Semi-furnished','furnished':'Fully furnished'},optional:true)],
        choice('possession','Possession',{'ready_to_move':'Ready to move','under_construction':'Under construction'},optional:true),
        choice('rera_status','RERA status',{'registered':'Registered','not_registered':'Not registered','not_applicable':'Not applicable'},optional:true),
      ],subtitle:'Optional'),
    ]; }
    return [
      section('Property photos',Icons.collections_outlined,[
        OutlinedButton.icon(onPressed:busy||photos.length+savedPhotos.length>=maxPhotos?null:pickPhotos,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos · ${photos.length+savedPhotos.length}/5')),
        Text('JPEG, PNG or WebP · 5 MB each · 15 MB total',style:Theme.of(context).textTheme.bodySmall),
        if(editing)Text('Photo changes save immediately.',style:Theme.of(context).textTheme.bodySmall),
        const SizedBox(height:10),
        Wrap(spacing:8,runSpacing:8,children:[
          for(final p in savedPhotos)savedImage(p),
          for(final p in photos)Stack(children:[
            ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(photoBytes[p]!,width:100,height:100,fit:BoxFit.cover)),
            if(p==photos.first&&savedPhotos.isEmpty)Positioned(bottom:4,left:4,child:Container(color:Colors.black54,padding:const EdgeInsets.all(4),child:const Text('Cover',style:TextStyle(color:Colors.white,fontSize:11)))),
            Positioned(top:0,right:0,child:IconButton.filledTonal(tooltip:'Remove photo',onPressed:busy?null:()=>removePhoto(p),icon:const Icon(Icons.close,size:16))),
          ]),
        ]),
        if(editing&&photos.isNotEmpty)FilledButton.tonalIcon(onPressed:busy?null:uploadSelected,icon:const Icon(Icons.cloud_upload_outlined),label:Text('Upload ${photos.length} selected photos')),
      ],subtitle:'Optional'),
      section('Listing details',Icons.description_outlined,[input('title','Title *',requiredField:true,limit:180),input('description','Notes / description *',requiredField:true,lines:4,limit:5000,hint:'Describe the property and nearby amenities')]),
      preview(),
    ];
  }
  @override
  Widget build(BuildContext context) {
    final c=Theme.of(context).colorScheme;
    final theme=Theme.of(context);
    const names=['Property type','Location','Price & budget','Specifications','Photos & publish'];
    const headings=['What are you listing?','Where is the property?','Set your asking price','Describe the property','Make your listing stand out'];
    const descriptions=['Choose the transaction and property type.','Choose a map pin or enter the address manually.','Set a fixed price or a price range.','Add the available area, room counts and other details.','Add photos, a title and a description, then review before posting.'];
    return Scaffold(
      backgroundColor:c.surfaceContainerLowest,
      appBar:AppBar(title:Text(editing?'Edit property':'Add property')),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:600),child:Column(children:[
        Material(color:c.surface,child:Padding(padding:const EdgeInsets.fromLTRB(20,10,20,16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(Icons.groups_outlined,size:19,color:c.primary),const SizedBox(width:8),
            Expanded(child:Text(widget.group['name']?.toString()??'',maxLines:1,overflow:TextOverflow.ellipsis,
              style:TextStyle(color:c.onSurfaceVariant,fontWeight:FontWeight.w600))),
            Text('Step ${step+1} of $stepCount',style:theme.textTheme.labelLarge?.copyWith(color:c.primary,fontWeight:FontWeight.w700)),
          ]),
          const SizedBox(height:14),
          Row(children:List.generate(stepCount,(i)=>Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:
            Container(height:6,decoration:BoxDecoration(color:i<=step?c.primary:c.outlineVariant,borderRadius:BorderRadius.circular(20))),
          )))),
          const SizedBox(height:9),
          Text(names[step],style:theme.textTheme.labelLarge?.copyWith(fontWeight:FontWeight.w700)),
        ]))),
        if(busy)const LinearProgressIndicator(),
        Expanded(child:SingleChildScrollView(
          key:ValueKey(step), keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
          padding:const EdgeInsets.fromLTRB(18,22,18,28),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,
            spacing:18,children:[
              Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(headings[step],style:theme.textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
                const SizedBox(height:9),Text(descriptions[step],style:theme.textTheme.bodyMedium?.copyWith(color:c.onSurfaceVariant,height:1.45)),
              ])),
              if(error!=null)Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:c.errorContainer,borderRadius:BorderRadius.circular(14)),
                child:Row(children:[Icon(Icons.error_outline,color:c.onErrorContainer),const SizedBox(width:12),Expanded(child:Text(error!,style:TextStyle(color:c.onErrorContainer)))])),
              ...page(),
            ]))),
        ),
        Material(color:c.surface,elevation:2,child:Padding(padding:const EdgeInsets.fromLTRB(20,14,20,16),child:Row(children:[
          OutlinedButton(style:OutlinedButton.styleFrom(minimumSize:const Size(88,52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
            onPressed:busy?null:(){if(step==0){Navigator.pop(context);}else{setState((){step--;error=null;});}},child:Text(step==0?'Cancel':'Back')),
          const SizedBox(width:12),
          Expanded(child:FilledButton.icon(style:FilledButton.styleFrom(minimumSize:const Size(0,52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
            onPressed:busy?null:next,icon:Icon(step<stepCount-1?Icons.arrow_forward:Icons.send_outlined),
            label:Text(busy?'Please wait…':step<stepCount-1?'Continue':editing?'Save changes':'Post property'))),
        ]))),
      ])))),
    );
  }
}

class _ListingError implements Exception {
  final dynamic raw;
  const _ListingError(this.raw);
  Map get errors => raw is Map && raw['errors'] is Map ? raw['errors'] as Map : const {};
  int? get step {
    if(errors.isEmpty)return null;
    final keys=errors.keys.map((k)=>k.toString()).toList();
    if(keys.any((k)=>['transaction_type','property_type'].contains(k)))return 0;
    if(keys.any((k)=>const ['state_id','district_id','city_id','locality_id','states_id','districts_id','cities_or_talukas_id','localities_id','locality_name','manual_locality_name','address','pincode','latitude','longitude'].contains(k)))return 1;
    if(keys.any((k)=>const ['price','price_max','price_type'].contains(k)))return 2;
    if(keys.any((k)=>const ['bedrooms','bathrooms','kitchens','balconies','floor_number','total_floors','area','area_type','furnishing','possession','rera_status'].contains(k)))return 3;
    return 4;
  }
  @override String toString(){
    if(errors.isNotEmpty)return errors.entries.map((e)=>e.value is List&&(e.value as List).isNotEmpty?(e.value as List).first.toString():e.value.toString()).join('\n');
    return raw is Map?raw['message']?.toString()??'Request failed':'Request failed';
  }
}
class _PlaceDialog extends StatefulWidget {
  final String kind;
  final Future<List<Map<String,dynamic>>> Function(String) load;
  final Future<Map<String,dynamic>> Function(String,String)? create;
  const _PlaceDialog({required this.kind,required this.load,this.create});
  @override State<_PlaceDialog> createState()=>_PlaceDialogState();
}
class _PlaceDialogState extends State<_PlaceDialog> {
  final query=TextEditingController();
  late Future<List<Map<String,dynamic>>> rows;
  String type='';
  bool saving=false;
  String? error;
  @override void initState(){super.initState();type=widget.kind=='city'?'city':'village';rows=widget.load('');}
  @override void dispose(){query.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text('Select ${widget.kind}'),content:SizedBox(width:400,height:380,child:Column(children:[
    TextField(controller:query,decoration:InputDecoration(hintText:'Search',suffixIcon:IconButton(icon:const Icon(Icons.search),onPressed:()=>setState(()=>rows=widget.load(query.text)))),onSubmitted:(v)=>setState(()=>rows=widget.load(v))),
    Expanded(child:FutureBuilder(future:rows,builder:(context,s){
      if(s.hasError)return const Center(child:Text('Could not load places. Search to retry.'));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      final items=s.data!.where((r)=>(r['name']?.toString()??'').toLowerCase().contains(query.text.toLowerCase())).toList();
      return ListView(children:items.map((r)=>ListTile(title:Text(r['name']?.toString()??''),onTap:()=>Navigator.pop(context,r))).toList());
    })),
    if(widget.create!=null)...[
      if(widget.kind!='district')DropdownButton<String>(value:type,items:(widget.kind=='city'?['city','taluka']:['village','locality']).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>type=v!)),
      TextButton(onPressed:saving?null:()async{if(query.text.trim().length<2)return;setState(()=>saving=true);try{final r=await widget.create!(query.text.trim(),type);if(context.mounted)Navigator.pop(context,r);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>saving=false);}},child:const Text('Add missing place')),
      if(error!=null)Text(error!),
    ],
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel'))]);
}
