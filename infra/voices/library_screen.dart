import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../support/voices.dart';
import '../controllers/app_ctrl.dart';

class VoiceLibrary extends StatefulWidget {
  final AppCtrl controller;
  const VoiceLibrary(this.controller,{super.key});
  @override
  State<VoiceLibrary> createState()=>_VoiceLibraryState();
}

class _VoiceLibraryState extends State<VoiceLibrary> {
  static const store=FlutterSecureStorage();
  static const storageKey='bacy_voice_favourites_v1';
  final stars=<String>{};
  final search=TextEditingController();
  String region='',gender='',provider='',status='';
  bool favourites=false,busy=false,loaded=false;
  AppCtrl get ctrl=>widget.controller;
  @override
  void initState(){
    super.initState();
    load();
  }
  Future<void> load() async {
    try {
      final values=jsonDecode(await store.read(key:storageKey)??'[]') as List;
      stars.addAll(values.whereType<String>().where(voiceIndex.containsKey));
    } catch (_) {status='Favourites unavailable.';return;}
    finally {if(mounted) setState((){});}
    if (mounted) setState(()=>loaded=true);
  }
  @override
  void dispose(){search.dispose();super.dispose();}
  Future<void> star(String key) async {
    if(!loaded)return;
    setState(()=>loaded=false);
    final next={...stars};
    if(!next.remove(key))next.add(key);
    try {
      await store.write(key:storageKey,value:jsonEncode(next.toList()));
      stars..clear()..addAll(next);
    } catch (_) {status='Could not save favourite.';}
    if(mounted)setState(()=>loaded=true);
  }
  Future<void> request(String action, String key) async {
    if(busy)return;
    setState((){busy=true;status='Connecting…';});
    try {
      status=action=='select' ? await ctrl.chooseLibraryVoice(key) : await ctrl.libraryRequest(action,key);
    } catch (_) {status='Voice change unconfirmed.';}
    if(mounted)setState(()=>busy=false);
  }
  Widget filter(String hint,String current,List<String> values,ValueChanged<String> change) {
    return Container(padding:const EdgeInsets.symmetric(horizontal:12),margin:const EdgeInsets.only(right:8),
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(16),color:const Color(0xff20242c)),
      child:DropdownButtonHideUnderline(child:DropdownButton<String>(
        dropdownColor:const Color(0xff20242c),value:current,
        items:[for(final v in ['',...values])DropdownMenuItem(value:v,child:Text(v.isEmpty?hint:v))],
        onChanged:(v){if(v!=null)setState(()=>change(v));})));
  }
  @override
  Widget build(BuildContext context)=>Theme(data:ThemeData.dark(useMaterial3:true),child:ListenableBuilder(
    listenable:ctrl,builder:(context,_){
      final active=voiceIndex[ctrl.selectedVoice]??originalVoice;
      final shown=bacyVoices.where((v)=>(!favourites||stars.contains(v.key))&&v.matches(search.text,region,gender,provider)).toList();
      return Scaffold(backgroundColor:const Color(0xff0b0d12),
        appBar:AppBar(title:const Text('Voice library'),actions:[
          IconButton(tooltip:'About credits',icon:const Icon(Icons.info_outline),onPressed:()=>showDialog<void>(
            context:context,builder:(ctx)=>AlertDialog(title:const Text('LiveKit Inference'),content:const SingleChildScrollView(child:Text(
              'English speech • prices in USD per million characters at published Build/Ship rates. Your session minutes are counted separately. Previews, checks and spoken replies use inference credits in addition to normal voice usage. Plan rates and balances vary. Check the LiveKit dashboard before using metered voices. No plan changes or purchases are made here.\n\nIf synthesis fails, BACY uses its native voice and sends a notice. Puck and Florence use the previous reconnect process.')),
            actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))])))]),
        body:SafeArea(child:Padding(padding:const EdgeInsets.symmetric(horizontal:14),child:Column(children:[
          ListTile(contentPadding:EdgeInsets.zero,title:Text(active.name,style:const TextStyle(color:Color(0xff96dcff),fontWeight:FontWeight.bold)),
            subtitle:Text('${active.provider}  •  ${active.accent}'),trailing:TextButton(onPressed:busy||active==originalVoice?null:()=>request('select','voice1'),child:const Text('Restore original'))),
          TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(hintText:'Search voices, accents or styles',prefixIcon:const Icon(Icons.search),
            suffixIcon:IconButton(tooltip:'Favourites',icon:Icon(favourites?Icons.star:Icons.star_outline,color:const Color(0xffffd478)),onPressed:()=>setState(()=>favourites=!favourites)),
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(18)))),
          const SizedBox(height:10),
          SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
            filter('All accents',region,bacyVoices.map((v)=>v.accent).toSet().toList()..sort(),(v)=>region=v),
            filter('All genders',gender,['Female','Male'],(v)=>gender=v),
            filter('All providers',provider,bacyVoices.map((v)=>v.provider).toSet().toList()..sort(),(v)=>provider=v)])),
          Row(children:[Expanded(child:Text('${shown.length} voices • English',style:const TextStyle(color:Colors.white70))),
            TextButton(onPressed:busy?null:()=>request('stop',''),child:const Text('Stop previews'))]),
          if(status.isNotEmpty)Text(status,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xff96dcff))),
          Expanded(child:shown.isEmpty?const Center(child:Text('No matching voices')):ListView.separated(
            keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount:shown.length,separatorBuilder:(_,i)=>const Divider(height:1,color:Colors.white12),
            itemBuilder:(context,i){
              final v=shown[i];final selected=active.key==v.key;
              return Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Expanded(child:Text(v.name,style:TextStyle(fontSize:18,fontWeight:FontWeight.w600,color:selected?const Color(0xff96dcff):Colors.white))),
                  if(v.inference)IconButton(tooltip:'Preview ${v.name}',onPressed:busy?null:()=>request('preview',v.key),icon:const Icon(Icons.play_circle_outline)),
                  IconButton(tooltip:'Favourite ${v.name}',onPressed:loaded?()=>star(v.key):null,icon:Icon(stars.contains(v.key)?Icons.star:Icons.star_border,color:const Color(0xffffd478))),
                  TextButton(onPressed:busy||selected?null:()=>request('select',v.key),child:Text(selected?'Active':'Use'))]),
                Text([v.accent,v.gender,v.provider].where((s)=>s.isNotEmpty).join('  •  ')),
                if(v.description.isNotEmpty)Text(v.description,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70)),
                Text(v.rate,style:const TextStyle(color:Colors.white60,fontSize:12))]));
            })),
          const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('LiveKit previews and speech use inference credits.',style:TextStyle(color:Colors.white70,fontSize:12)))
        ]))));
    }));
}

class VoiceNotice extends StatefulWidget {
  final String message;
  final AppCtrl controller;
  const VoiceNotice({required this.message,required this.controller,super.key});
  @override
  State<VoiceNotice> createState()=>_VoiceNoticeState();
}
class _VoiceNoticeState extends State<VoiceNotice> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds:6),(){
      if(mounted) widget.controller.dismissVoiceNotice();
    });
  }
  @override
  Widget build(BuildContext context)=>Material(color:const Color(0xff17374a),
    borderRadius:BorderRadius.circular(14),child:ListTile(
      title:Text(widget.message,style:const TextStyle(color:Colors.white,fontSize:14)),
      trailing:IconButton(icon:const Icon(Icons.close),onPressed:widget.controller.dismissVoiceNotice)));
}
