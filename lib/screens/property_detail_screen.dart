import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../elements/property_map_picker.dart';
import '../elements/property_location_map.dart';
import '../services/api_urls.dart';
import '../services/property_service.dart';

typedef PropertyDetailLoader = Future<Map<String, dynamic>> Function(int id, String token);
typedef PropertyPinPicker = Future<LatLng?> Function(BuildContext context, PropertyLocationData location);
typedef PropertyPinSaver = Future<void> Function(int id, String token, double latitude, double longitude);

/// Full, authorized listing read used by group timelines and private inquiries.
class PropertyDetailScreen extends StatefulWidget {
  const PropertyDetailScreen({super.key, required this.propertyId, required this.token,
    this.showInquiry = false, this.loader, this.mapBuilder, this.pinPicker, this.pinSaver});
  final int propertyId;
  final String token;
  final bool showInquiry;
  final PropertyDetailLoader? loader;
  final PropertyMapBuilder? mapBuilder;
  final PropertyPinPicker? pinPicker;
  final PropertyPinSaver? pinSaver;

  @override State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  Map<String, dynamic>? property;
  String? error;
  bool loading = true;
  bool _savingPin = false;
  int _photoIndex = 0;

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {loading = true; error = null; property = null; _photoIndex = 0;});
    try {
      final data = await (widget.loader ?? PropertyService.fetchPropertyDetails)(widget.propertyId, widget.token);
      if (mounted) setState(() => property = data);
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? _value(dynamic v) {
    if (v == null || v.toString().trim().isEmpty) return null;
    return v.toString();
  }
  String? _human(dynamic v) {
    final text = _value(v);
    if (text == null) return null;
    const names = {'buy':'For sale','rent':'For rent','lease':'For lease',
      'apartment':'Apartment','villa':'Villa','plot':'Plot','commercial':'Commercial',
      'semi_furnished':'Semi-furnished','furnished':'Fully furnished','unfurnished':'Unfurnished',
      'ready_to_move':'Ready to move','under_construction':'Under construction',
      'registered':'Registered','not_registered':'Not registered','not_applicable':'Not applicable'};
    return names[text] ?? text.replaceAll('_', ' ');
  }
  String? _relationName(dynamic v) => v is Map ? _value(v['name']) : null;
  String _money(dynamic v) {
    final n = double.tryParse(v?.toString() ?? '');
    if (n == null || !n.isFinite) return '';
    String compact(double value) => value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (n >= 10000000) return '₹${compact(n/10000000)} Cr';
    if (n >= 100000) return '₹${compact(n/100000)} L';
    return '₹${compact(n)}';
  }

  List<String> _images(Map<String,dynamic> p) {
    final result = <String>{};
    final raw = p['property_images'];
    if (raw is List) {
      for (final row in raw) {
        final url = row is Map ? row['url'] : row;
        if (url is! String || url.trim().isEmpty) continue;
        try {
          final uri = Uri.parse(ApiUrls.domainbaseUrl).resolve(url);
          if (ApiUrls.allowsMedia(uri)) result.add(uri.toString());
        } catch (_) { /* Omit malformed and untrusted media URLs. */ }
      }
    }
    return result.toList();
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    final theme=Theme.of(context), c=theme.colorScheme;
    return Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color:c.surface,
      border: Border.all(color:c.outlineVariant),borderRadius:BorderRadius.circular(20)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,spacing:16,children:[
        Row(children:[Icon(icon,color:c.primary,size:22),const SizedBox(width:10),
          Expanded(child:Text(title,style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)))]),
        ...children,
      ]),
    );
  }

  Widget _fact(String label, String value) {
    final theme=Theme.of(context);
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:theme.textTheme.labelMedium?.copyWith(color:theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height:6),Text(value,style:theme.textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w700)),
    ]);
  }

  Widget _gallery(Map<String,dynamic> p) {
    final images=_images(p), c=Theme.of(context).colorScheme;
    if(images.isEmpty) {
      return Container(height:160,decoration:BoxDecoration(color:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(18)),
        child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.apartment_outlined,size:42,color:c.onSurfaceVariant),
          const SizedBox(height:10),const Text('No published photos')]));
    }
    return ClipRRect(borderRadius:BorderRadius.circular(18),child:AspectRatio(aspectRatio:4/3,
      child:Stack(fit:StackFit.expand,children:[
        PageView.builder(itemCount:images.length,onPageChanged:(i)=>setState(()=>_photoIndex=i),
          itemBuilder:(_,i)=>Image.network(images[i],fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:c.surfaceContainerHighest,child:const Center(child:Icon(Icons.broken_image_outlined,size:40))))),
        if(images.length>1)Positioned(bottom:12,right:12,child:DecoratedBox(decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(12)),
          child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),
            child:Text('${_photoIndex+1} / ${images.length}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700))))),
      ]),
    ));
  }

  Future<LatLng?> _choosePin(BuildContext context,PropertyLocationData location) async {
    final result=await Navigator.push<Map<String,dynamic>>(context,MaterialPageRoute(builder:(_)=>PropertyMapPicker(
      initialPin:location.pin, initialSearchQuery:location.summary.isEmpty?null:location.summary,
      address:location.fields['Full address'], resolveAddress:false,
    )));
    final point=result?['latlng'];
    return point is LatLng?point:null;
  }

  Future<void> _savePin(PropertyLocationData location) async {
    if(_savingPin || property?['can_edit_location'] != true)return;
    setState(()=>_savingPin=true);
    try {
      final point=await (widget.pinPicker??_choosePin)(context,location);
      if(!mounted||point==null)return;
      if(PropertyLocationData.parsePin(point.latitude,point.longitude)==null) {
        throw Exception('Select a valid map location.');
      }
      await (widget.pinSaver??PropertyService.savePropertyPin)(widget.propertyId,widget.token,point.latitude,point.longitude);
      if(!mounted)return;
      // Re-read the authoritative record. Never display an optimistic pin as saved.
      await _load();
      if(!mounted)return;
      final actual=property==null?null:PropertyLocationData.fromJson(property!).pin;
      if(actual==null || (actual.latitude-point.latitude).abs()>0.000001 || (actual.longitude-point.longitude).abs()>0.000001) {
        throw Exception('Could not verify the saved pin. Reload the listing and try again.');
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Map pin saved.')));
    } catch(e) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));
    } finally {
      if(mounted)setState(()=>_savingPin=false);
    }
  }

  Widget _locationSection(PropertyLocationData location) {
    final point=location.pin, query=location.mapQuery;
    final c=Theme.of(context).colorScheme;
    return _section('Location',Icons.location_on_outlined,[
      if(location.fields['Full address']!=null)_fact('Full address',location.fields['Full address']!),
      if(point!=null)...[
        ClipRRect(borderRadius:BorderRadius.circular(14),child:SizedBox(
          height:220,child:widget.mapBuilder?.call(point,false)??PropertyLocationMap(pin:point),
        )),
        Row(children:[
          Icon(Icons.location_on,size:16,color:c.primary),const SizedBox(width:6),
          Expanded(child:Text('Saved map pin · ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
            style:Theme.of(context).textTheme.bodySmall?.copyWith(color:c.onSurfaceVariant))),
        ]),
        FilledButton.tonalIcon(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>
          PropertyLocationScreen(location:location,mapBuilder:widget.mapBuilder))),
          icon:const Icon(Icons.fullscreen),label:const Text('Larger map')),
        OutlinedButton.icon(onPressed:()=>openPropertyMap(context,query!),
          icon:const Icon(Icons.directions_outlined),label:const Text('Open in Maps')),
      ] else ...[
        Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(
          color:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(12)),
          child:Row(children:[Icon(Icons.location_off_outlined,color:c.onSurfaceVariant),const SizedBox(width:10),
            Expanded(child:Text(query==null?'Location not provided.':'Map pin not saved. Search the supplied address to find the area.'))])),
        if(query!=null)OutlinedButton.icon(onPressed:()=>openPropertyMap(context,query),
          icon:const Icon(Icons.search),label:const Text('Search address')),
      ],
      if(property?['can_edit_location']==true)
        FilledButton.tonalIcon(onPressed:_savingPin?null:()=>_savePin(location),
          icon:_savingPin?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.add_location_alt_outlined),
          label:Text(_savingPin?'Saving location…':point==null?'Add map pin':'Change map pin')),
      if(location.fields.keys.any((key)=>key!='Full address'))
        LayoutBuilder(builder:(context,box)=>Wrap(spacing:18,runSpacing:18,children:[
          for(final entry in location.fields.entries)if(entry.key!='Full address')
            SizedBox(width:box.maxWidth<230?box.maxWidth:(box.maxWidth-18)/2,child:_fact(entry.key,entry.value)),
        ])),
    ]);
  }

  List<Widget> _content(Map<String,dynamic> p) {
    final theme=Theme.of(context), c=theme.colorScheme;
    final price=_money(p['price']), high=_money(p['price_max']);
    final priceMin=double.tryParse(p['price']?.toString()??'');
    final priceMax=double.tryParse(p['price_max']?.toString()??'');
    final amount=price.isEmpty?'Price not specified':price+(priceMin!=null&&priceMax!=null&&priceMax>priceMin?' – $high':'')+(p['price_type']=='Monthly'?' / month':'');
    final details=<String,String?>{
      'Property type':_human(p['property_type']),
      'Transaction':_human(p['transaction_type']),
      'Area':_value(p['area'])==null?null:'${p['area']} ${p['area_type']??''}',
      'Bedrooms / BHK':_value(p['bedrooms']), 'Bathrooms':_value(p['bathrooms']),
      'Kitchens':_value(p['kitchens']), 'Balconies':_value(p['balconies']),
      'Floor':p['floor_number']?.toString()=='0'?'Ground floor':_value(p['floor_number']),
      'Total floors':_value(p['total_floors']), 'Furnishing':_human(p['furnishing']),
      'Possession':_human(p['possession']),'RERA status':_human(p['rera_status']),
    };
    final location=PropertyLocationData.fromJson(p);
    final type=[_human(p['transaction_type']),_human(p['property_type'])].whereType<String>().join(' · ');
    return [
      _gallery(p),
      Column(crossAxisAlignment:CrossAxisAlignment.start,spacing:10,children:[
        if(type.isNotEmpty)Text(type,style:theme.textTheme.labelLarge?.copyWith(color:c.primary,fontWeight:FontWeight.w700)),
        Text(amount,style:theme.textTheme.headlineMedium?.copyWith(color:c.primary,fontWeight:FontWeight.w800)),
        Text(_value(p['title'])??'Property listing',style:theme.textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
        if(location.summary.isNotEmpty)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Icon(Icons.location_on_outlined,color:c.primary,size:20),const SizedBox(width:8),
          Expanded(child:Text(location.summary,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:c.onSurfaceVariant))),
        ]),
        if(_relationName(p['group'])!=null)Text('Group: ${_relationName(p['group'])}',style:TextStyle(color:c.onSurfaceVariant)),
        if(_value(p['moderation_status'])!=null&&p['moderation_status']!='approved')Text('Listing status: ${_human(p['moderation_status'])}',style:TextStyle(color:c.onSurfaceVariant)),
      ]),
      _locationSection(location),
      if(details.values.any((v)=>v!=null))_section('Property specifications',Icons.home_work_outlined,[
        LayoutBuilder(builder:(context,box)=>Wrap(spacing:18,runSpacing:22,children:[
          for(final e in details.entries)if(e.value!=null)SizedBox(width:box.maxWidth<230?box.maxWidth:(box.maxWidth-18)/2,child:_fact(e.key,e.value!)),
        ])),
      ]),
      _section('Description',Icons.description_outlined,[
        Text(_value(p['description'])??'No description provided.',style:theme.textTheme.bodyLarge?.copyWith(height:1.5)),
      ]),
    ];
  }

  @override Widget build(BuildContext context) {
    final c=Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor:c.surfaceContainerLowest,
      appBar:AppBar(title:const Text('Property details')),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:600),child:
        loading?const Center(child:CircularProgressIndicator()):
        property==null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Icon(Icons.home_outlined,size:44,color:c.onSurfaceVariant),const SizedBox(height:16),
          Text(error??'Property details are unavailable.',textAlign:TextAlign.center),
          const SizedBox(height:16),OutlinedButton.icon(onPressed:_load,icon:const Icon(Icons.refresh),label:const Text('Retry')),
        ]))):Column(children:[
          Expanded(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,spacing:20,children:_content(property!)))),
          if(widget.showInquiry)Material(color:c.surface,elevation:2,child:Padding(padding:const EdgeInsets.fromLTRB(20,12,20,16),child:SizedBox(width:double.infinity,height:52,
            child:FilledButton.icon(onPressed:()=>Navigator.pop(context,true),icon:const Icon(Icons.chat_outlined),label:const Text('Private inquiry'))))),
        ]),
      ))),
    );
  }
}
