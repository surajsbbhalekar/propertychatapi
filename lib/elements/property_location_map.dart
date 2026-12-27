import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Read-only listing coordinates. Missing or invalid coordinates must never
/// be replaced with a default city, current device position, or an invented pin.
class PropertyLocationData {
  const PropertyLocationData({this.pin, required this.fields});
  final LatLng? pin;
  final Map<String,String> fields;

  static String? _text(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty || text.toLowerCase() == 'null' ? null : text;
  }

  static String? _name(dynamic value) => value is Map ? _text(value['name']) : value is String ? _text(value) : null;

  static LatLng? parsePin(dynamic latitude,dynamic longitude) {
    final lat=double.tryParse(latitude?.toString().trim()??'');
    final lng=double.tryParse(longitude?.toString().trim()??'');
    return lat!=null&&lng!=null&&lat.isFinite&&lng.isFinite&&lat.abs()<=90&&lng.abs()<=180?LatLng(lat,lng):null;
  }

  factory PropertyLocationData.fromJson(Map<String,dynamic> property) {
    final pin=parsePin(property['latitude'],property['longitude']);
    final location=<String,String?>{
      'State':_name(property['state']),
      'District':_name(property['district']),
      'City / Taluka':_name(property['city']),
      'Village / Locality':_name(property['locality'])??_text(property['manual_locality_name']),
      'Full address':_text(property['address']),
      'PIN code':_text(property['pincode']),
    };
    return PropertyLocationData(
      pin:pin,
      fields:{for(final entry in location.entries)if(entry.value!=null)entry.key:entry.value!},
    );
  }

  String get summary {
    final names=<String>{};
    for(final key in ['Full address','Village / Locality','City / Taluka','District','State','PIN code']) {
      final value=fields[key];
      if(value!=null)names.add(value);
    }
    return names.join(', ');
  }

  String? get mapQuery {
    final point=pin;
    if(point!=null)return '${point.latitude},${point.longitude}';
    return summary.isEmpty?null:summary;
  }
}

/// Shared listing map. Preview is fixed so vertical scrolling stays responsive;
/// the expanded view allows pan/zoom without modifying the saved location.
class PropertyLocationMap extends StatelessWidget {
  const PropertyLocationMap({super.key, required this.pin, this.interactive=false, this.baseLayer});
  final LatLng pin;
  final bool interactive;
  // Allows deterministic widget tests without HTTP tile requests.
  final Widget? baseLayer;

  @override
  Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    return Stack(fit:StackFit.expand,children:[
      ColoredBox(color:colors.surfaceContainerHighest,child:FlutterMap(
        options:MapOptions(initialCenter:pin,initialZoom:16,minZoom:3,maxZoom:19,
          interactionOptions:InteractionOptions(flags:interactive?InteractiveFlag.all:InteractiveFlag.none)),
        children:[
          baseLayer??TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.spot365.app'),
          MarkerLayer(markers:[Marker(point:pin,width:44,height:44,alignment:Alignment.topCenter,
            child:Semantics(label:'Saved property location pin',child:Icon(Icons.location_pin,size:44,color:colors.primary)))]),
        ],
      )),
      Positioned(right:0,bottom:0,child:Material(color:Colors.white.withValues(alpha:.9),child:InkWell(
        onTap:() async {
          try { await launchUrl(Uri.https('www.openstreetmap.org','/copyright'),mode:LaunchMode.externalApplication); } catch (_) {}
        },
        child:const Padding(padding:EdgeInsets.symmetric(horizontal:7,vertical:4),
          child:Text('© OpenStreetMap contributors',style:TextStyle(fontSize:10,color:Colors.black87))),
      ))),
    ]);
  }
}

Future<void> openPropertyMap(BuildContext context,String query) async {
  final uri=Uri.https('www.google.com','/maps/search/',{'api':'1','query':query});
  try {if(await launchUrl(uri,mode:LaunchMode.externalApplication))return;}catch(_){}
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open location.')));
}

typedef PropertyMapBuilder = Widget Function(LatLng pin, bool interactive);

/// Expanded map never asks for device location or changes the listing pin.
class PropertyLocationScreen extends StatelessWidget {
  const PropertyLocationScreen({super.key,required this.location,this.mapBuilder});
  final PropertyLocationData location;
  final PropertyMapBuilder? mapBuilder;

  @override
  Widget build(BuildContext context) {
    final point=location.pin;
    final c=Theme.of(context).colorScheme;
    return Scaffold(
      appBar:AppBar(title:const Text('Property location')),
      body:SafeArea(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Expanded(child:point==null?const Center(child:Text('No map pin saved')):(mapBuilder?.call(point,true)??PropertyLocationMap(pin:point,interactive:true))),
        Material(color:c.surface,elevation:3,child:Padding(padding:const EdgeInsets.all(18),
          child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if(location.summary.isNotEmpty)Text(location.summary,maxLines:4,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.titleSmall),
            if(point!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(
              '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
              style:Theme.of(context).textTheme.bodySmall)),
            const SizedBox(height:12),
            if(location.mapQuery!=null)FilledButton.icon(onPressed:()=>openPropertyMap(context,location.mapQuery!),
              icon:const Icon(Icons.directions_outlined),label:Text(point!=null?'Open in Maps':'Search address in Maps')),
          ]))),
      ])),
    );
  }
}
