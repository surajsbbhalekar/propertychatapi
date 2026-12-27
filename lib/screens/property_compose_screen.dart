import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../elements/property_map_picker.dart';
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
  final form = GlobalKey<FormState>();
  final selections = <String, Map<String, dynamic>>{};
  final options = <String, String>{};
  List<dynamic> savedPhotos = [];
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
    for (final key in ['title','description','address','pincode','bedrooms','bathrooms','kitchens','balconies','area','floor_number','total_floors']) {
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
    final lat = double.tryParse(p['latitude']?.toString() ?? '');
    final lng = double.tryParse(p['longitude']?.toString() ?? '');
    if (lat != null && lng != null) pin = LatLng(lat,lng);
    if (p['property_images'] is List) savedPhotos = List.of(p['property_images'] as List);
  }
  @override
  void dispose() { for (final c in fields.values) { c.dispose(); } super.dispose(); }
  Map<String,String> get headers => {'Authorization':'Bearer ${widget.token}','Accept':'application/json','Content-Type':'application/json'};
  Future<dynamic> request(String path, {Map<String,dynamic>? data}) async {
    final uri = Uri.parse('${ApiUrls.baseUrl}/$path');
    final response = await (data == null ? http.get(uri,headers:headers) : http.post(uri,headers:headers,body:jsonEncode(data))).timeout(const Duration(seconds:30));
    final decoded = jsonDecode(response.body);
    if (response.statusCode >= 300) throw Exception(decoded is Map ? decoded['message'] ?? 'Request failed' : 'Request failed');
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
    });
  }
  Widget place(String label,String kind,String path,{String? createPath}) => ListTile(
    contentPadding:EdgeInsets.zero, title:Text(label), subtitle:Text(selections[kind]?['name']?.toString() ?? 'Select $label'),
    trailing:const Icon(Icons.chevron_right), onTap:busy?null:()=>choosePlace(kind,path,createPath:createPath));
  Widget input(String key,String label,{bool requiredField=false,bool number=false,int? max,int? min,int lines=1,int? limit}) => Padding(
    padding:const EdgeInsets.only(bottom:12),child:TextFormField(controller:field(key), enabled:!busy, maxLines:lines,maxLength:limit, keyboardType:number?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,
      decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),
      validator:(value) {
        final v=value?.trim()??'';
        if(v.isEmpty) return requiredField?'Required':null;
        if(number){final n = max != null || min != null ? int.tryParse(v) : double.tryParse(v); if(n==null||!n.isFinite||n< (min??0)||(max!=null&&n>max)) return 'Enter a valid number';}
        if(key=='pincode'&&!RegExp(r'^\d{6}$').hasMatch(v))return 'Enter a 6-digit PIN code';
        return null;
      }));
  Widget choice(String key,String label,Map<String,String> values,{bool optional=false}) => Padding(
    padding:const EdgeInsets.only(bottom:14),child:DropdownButtonFormField<String>(
      initialValue:values.containsKey(options[key])?options[key]:null,isExpanded:true,
      decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),
      items:[if(optional) const DropdownMenuItem(value:'',child:Text('Not specified')), ...values.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value)))],
      onChanged:busy?null:(value)=>setState(()=>options[key]=value??''),validator: (value)=>!optional&&(value==null||value.isEmpty)?'Select $label':null));
  Widget chips(String key,String label,Map<String,String> values) => Padding(padding:const EdgeInsets.only(bottom:22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:8),
    Wrap(spacing:8,runSpacing:8,children:values.entries.map((e)=>ChoiceChip(label:Text(e.value),selected:options[key]==e.key,onSelected:busy?null:(_)=>setState(()=>options[key]=e.key))).toList())]));
  Widget pair(Widget a,Widget b)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:a),const SizedBox(width:12),Expanded(child:b)]);
  Future<void> mapPick() async {
    final result = await Navigator.push(context,MaterialPageRoute(builder:(_)=>PropertyMapPicker(initialSearchQuery:field('address').text.isEmpty?'India':field('address').text,address:field('address').text)));
    if(!mounted||result==null)return;
    setState((){pin=result['latlng'] as LatLng; if(result['address']!='Location Picked') field('address').text=result['address']?.toString()??'';});
  }
  String? validateStep() {
    if(step==0 && !['apartment','villa','plot','commercial'].contains(options['property_type'])) return 'Select a property type.';
    if(step==1) {
      if(!['state','district','city'].every(selections.containsKey)) return 'Select state, district and city / taluka.';
      final low=double.tryParse(field('price').text), high=double.tryParse(field('price_max').text);
      if(low==null||!low.isFinite||low<0||low*multiplier>9999999999999.99) return 'Enter a valid minimum price.';
      if(field('price_max').text.trim().isNotEmpty&&(high==null||!high.isFinite||high<low||high*multiplier>9999999999999.99)) return 'Maximum price must be at least minimum price.';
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
    if(step<2){setState((){error=null;step++;if(step==2&&field('title').text.isEmpty){final b=field('bedrooms').text;final t=options['property_type']!;field('title').text='${residential&&b.isNotEmpty&&b!='0'?'$b BHK ':''}${t[0].toUpperCase()}${t.substring(1)} in ${selections['city']?['name']}';}});return;}
    setState((){busy=true;error=null;});
    try {
      final data=<String,dynamic>{
        'transaction_type':transaction,'property_type':options['property_type'],'price_type':priceType,
        'price':double.parse(field('price').text)*multiplier,
        'price_max':field('price_max').text.trim().isEmpty?null:double.parse(field('price_max').text)*multiplier,
        for(final k in ['title','description','address','pincode','area']) k:field(k).text.trim(),
        'area_type':options['area_type'],'latitude':pin?.latitude,'longitude':pin?.longitude,
        for(final k in ['bedrooms','bathrooms','kitchens','balconies','floor_number','total_floors']) k:building&&(k!='bedrooms'||residential)?int.tryParse(field(k).text):null,
        'furnishing':building?options['furnishing']:null,'possession':options['possession'],'rera_status':options['rera_status'],
      };
      final ids={'state_id':'states_id','district_id':'districts_id','city_id':'cities_or_talukas_id','locality_id':'localities_id'};
      for(final e in ids.entries){data[editing?e.value:e.key]=selections[e.key.replaceAll('_id','')]?['id'];}
      if(editing){
        final id=widget.editing!['id'];
        if(selections['locality']!=null || widget.editing!['cities_or_talukas_id']?.toString()!=selections['city']?['id']?.toString()) data['manual_locality_name']=null;
        for(final k in data.keys.toList()){if(data[k]=='')data[k]=null;}
        await request('properties/update/$id',data:data);
      } else {
        data['spotthreesixtygroup_id']=widget.group['id'];
        await upload('property/add',data,photos);
      }
      if(!mounted)return;
      Navigator.pop(context,true);
    }catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> upload(String path,Map<String,dynamic> data,List<XFile> files) async {
    final req=http.MultipartRequest('POST',Uri.parse('${ApiUrls.baseUrl}/$path'));
    req.headers.addAll({'Authorization':'Bearer ${widget.token}','Accept':'application/json'});
    data.forEach((k,v){if(v!=null&&v!='')req.fields[k]=v.toString();});
    for(final photo in files){req.files.add(http.MultipartFile.fromBytes('property_images[]',await photo.readAsBytes(),filename:photo.name));}
    final res=await http.Response.fromStream(await req.send()).timeout(const Duration(seconds:60));
    if(res.statusCode>=300){final raw=jsonDecode(res.body);throw Exception(raw['message']??'Unable to save property');}
  }
  Future<void> pickPhotos() async {
    try {final picked=await ImagePicker().pickMultiImage(); if(!mounted)return;
      if(editing){if(picked.isEmpty)return;setState(()=>busy=true);await upload('properties/add-images/${widget.editing!['id']}',{},picked);final raw=await request('properties/${widget.editing!['id']}');if(mounted)setState(()=>savedPhotos=List.of(raw['data']['property_images']??[]));}
      else {setState(()=>photos.addAll(picked));}
    }catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> removeSaved(dynamic value) async {
    setState(()=>busy=true);
    try{await request('properties/remove-image/${widget.editing!['id']}',data:{'image_url':value is Map?value['url']:value});if(mounted)setState(()=>savedPhotos.remove(value));}
    catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context) {
    final green=Theme.of(context).colorScheme.primary;
    return Scaffold(appBar:AppBar(title:Text(editing?'Edit property':'Add property')),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(20,8,20,8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.group['name']?.toString()??'',style:TextStyle(color:green,fontWeight:FontWeight.w600)),
        const SizedBox(height:8),Row(children:List.generate(3,(i)=>Expanded(child:Container(height:4,margin:const EdgeInsets.only(right:4),color:i<=step?green:Theme.of(context).colorScheme.outlineVariant)))),
        const SizedBox(height:8),Text(['Type & intent','Location & details','Photos & preview'][step],style:Theme.of(context).textTheme.titleLarge),
      ])),
      Expanded(child:SingleChildScrollView(key:ValueKey(step),padding:const EdgeInsets.all(20),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(error!=null) Padding(padding:const EdgeInsets.only(bottom:12),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
        if(step==0)...[
          chips('transaction_type','Transaction type',{'buy':'Buy','rent':'Rent','lease':'Lease'}),
          chips('property_type','Property type',{'apartment':'Apartment','villa':'Villa','plot':'Plot','commercial':'Commercial'}),
        ],
        if(step==1)...[
          const Text('Location',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
          OutlinedButton.icon(onPressed:busy?null:mapPick,icon:const Icon(Icons.map_outlined),label:Text(pin==null?'Choose location on map':'Change saved map pin')),
          if(pin!=null) TextButton(onPressed:busy?null:()=>setState(()=>pin=null),child:const Text('Remove pin')),
          place('State *','state','states'),
          if(selections['state']!=null)place('District *','district','states/${selections['state']!['id']}/districts',createPath:'states/${selections['state']!['id']}/districts'),
          if(selections['district']!=null)place('City / Taluka *','city','locations/districts/${selections['district']!['id']}/cities',createPath:'districts/${selections['district']!['id']}/cities'),
          if(selections['city']!=null)place('Village / Locality','locality','cities/${selections['city']!['id']}/localities/search',createPath:'cities/${selections['city']!['id']}/localities'),
          input('address','Full address',limit:255),input('pincode','PIN code',limit:6),
          const Divider(),const Text('Asking price / budget',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
          Wrap(spacing:8,children:['lakh','crore'].map((u)=>ChoiceChip(label:Text(u=='lakh'?'₹ Lakhs':'₹ Cr'),selected:unit==u,onSelected:busy?null:(_){if(unit==u)return;setState((){final old=multiplier;unit=u;for(final k in ['price','price_max']){final n=double.tryParse(field(k).text);if(n!=null)field(k).text=(n*old/multiplier).toString();}});})).toList()),
          const SizedBox(height:12),pair(input('price','Minimum price *',number:true,requiredField:true),input('price_max','Maximum price',number:true)),
          if(transaction=='lease')choice('price_type','Lease payment basis',{'Monthly':'Monthly','Total':'Total amount'}),
          if(residential)input('bedrooms','Bedrooms / BHK',number:true,min:0,max:100),
          if(building)...[pair(input('bathrooms','Bathrooms',number:true,min:0,max:100),input('kitchens','Kitchens',number:true,min:0,max:100)),input('balconies','Balconies',number:true,min:0,max:100)],
          pair(input('area','Area',number:true,min:0),choice('area_type','Area unit',{'Sq.Ft':'Sq.Ft','Sq.M':'Sq.M','Acres':'Acres'})),
          const Divider(),const Text('Additional details',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:12),
          if(building)...[pair(input('floor_number','Floor (0 = ground)',number:true,min:0,max:200),input('total_floors','Total floors',number:true,min:1,max:200)),choice('furnishing','Furnishing',{'unfurnished':'Unfurnished','semi_furnished':'Semi-furnished','furnished':'Fully furnished'},optional:true)],
          choice('possession','Possession',{'ready_to_move':'Ready to move','under_construction':'Under construction'},optional:true),
          choice('rera_status','RERA status',{'registered':'Registered','not_registered':'Not registered','not_applicable':'Not applicable'},optional:true),
        ],
        if(step==2)...[
          OutlinedButton.icon(onPressed:busy?null:pickPhotos,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(editing?'Upload photos':'Add property photos')),
          for(final p in savedPhotos)ListTile(title:const Text('Saved photo'),subtitle:Text(p.toString(),maxLines:1,overflow:TextOverflow.ellipsis),trailing:IconButton(onPressed:busy?null:()=>removeSaved(p),icon:const Icon(Icons.delete_outline))),
          if(photos.isNotEmpty) SizedBox(height:100,child:ListView(scrollDirection:Axis.horizontal,children:photos.map((p)=>Stack(children:[Padding(padding:const EdgeInsets.all(4),child:FutureBuilder(future:p.readAsBytes(),builder:(context,s)=>s.data==null?const SizedBox(width:95):Image.memory(s.data!,width:95,height:95,fit:BoxFit.cover))),Positioned(right:0,child:IconButton(onPressed:busy?null:()=>setState(()=>photos.remove(p)),icon:const Icon(Icons.cancel,color:Colors.white)))] )).toList())),
          input('title','Title *',requiredField:true,limit:180),input('description','Notes / description *',requiredField:true,lines:4,limit:5000),
          Card(child:ListTile(leading:const Icon(Icons.apartment),title:Text('${options['property_type']} · ${selections['city']?['name']}'),subtitle:Text('₹${field('price').text} $unit · $transaction'))),
        ],
      ])))))),
      Padding(padding:const EdgeInsets.all(16),child:Row(children:[TextButton(onPressed:busy?null:(){if(step==0){Navigator.pop(context);}else{setState((){step--;error=null;});}},child:Text(step==0?'Cancel':'Back')),const Spacer(),FilledButton(style:FilledButton.styleFrom(backgroundColor:green),onPressed:busy?null:next,child:Text(busy?'Saving…':step<2?'Continue':editing?'Save changes':'Send property to chat'))])),
    ])))));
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
