import 'package:flutter/material.dart';
import 'package:spot365/model/ad.dart';
import 'package:spot365/services/ad_service.dart';
import 'package:url_launcher/url_launcher.dart';

class AppAdBanner extends StatefulWidget {const AppAdBanner({super.key,required this.placement,required this.token,this.service});final String placement;final String token;final AdService? service;@override State<AppAdBanner> createState()=>_AppAdBannerState();}
class _AppAdBannerState extends State<AppAdBanner>{static final Set<String> _seen={};late final AdService _service;AppAd? _ad;final String _session=DateTime.now().microsecondsSinceEpoch.toRadixString(36);
 @override void initState(){super.initState();_service=widget.service??AdService();_load();}
 Future<void> _load()async{final ad=await _service.fetch(widget.placement,widget.token);if(!mounted||ad==null)return;setState(()=>_ad=ad);final marker='${widget.placement}:${ad.id}';if(_seen.add(marker))await _service.impression(ad,widget.token,'imp-$_session-${ad.id}-${widget.placement}');}
 Future<void> _open()async{final ad=_ad;if(ad==null)return;final result=await _service.click(ad,widget.token,'clk-$_session-${ad.id}-${widget.placement}');if(result.destination!=null)await launchUrl(result.destination!,mode:LaunchMode.externalApplication);}
 @override Widget build(BuildContext context){final ad=_ad;if(ad==null)return const SizedBox.shrink();return Semantics(label:'Sponsored: ${ad.title}',button:true,child:Card(clipBehavior:Clip.antiAlias,margin:const EdgeInsets.symmetric(horizontal:16,vertical:8),child:InkWell(onTap:_open,child:Row(children:[if(ad.imageUrl!=null)SizedBox(width:110,height:86,child:Image.network(ad.imageUrl!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xffeeeeee)))),Expanded(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[const Text('Sponsored',style:TextStyle(fontSize:10,color:Colors.grey)),Text(ad.title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold)),if(ad.body?.isNotEmpty==true)Text(ad.body!,maxLines:2,overflow:TextOverflow.ellipsis),if(ad.buttonText?.isNotEmpty==true)Text(ad.buttonText!,style:TextStyle(color:Theme.of(context).colorScheme.primary,fontWeight:FontWeight.w600))])))]))));}
}
