import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'bacy_google.dart';

class BacyGoogleScreen extends StatefulWidget{
  const BacyGoogleScreen({super.key});
  @override State<BacyGoogleScreen> createState()=>_BacyGoogleScreenState();
}
class _BacyGoogleScreenState extends State<BacyGoogleScreen>{
  final api=BacyGoogle.instance;
  final selected=BacyGoogle.scopes.keys.where((s)=>s!='Write emails').toSet();
  final granted=<String>{};
  bool busy=false;
  String status='';
  @override void initState(){super.initState();_run(()async{await api.restore();await _refresh();});}
  Future<void> _refresh()async{
    granted.clear();
    for(final entry in BacyGoogle.scopes.entries){if(await api.granted(entry.value))granted.add(entry.key);}
  }
  Future<void> _run(Future<void> Function() task)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await task();}
    catch(e){if(mounted)setState(()=>status=e is StateError?e.message.toString():'Google access could not be completed.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void _open(String service)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_GoogleDataScreen(service:service)));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Google')),body:ListView(padding:const EdgeInsets.all(20),children:[
    Text(api.account==null?'One Google account':api.account!.email,style:Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height:10),const Text('Google will ask you to approve permissions after sign-in.'),
    if(!api.configured)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Google developer registration is required for this build. No account is connected.')),
    ExpansionTile(title:const Text('Choose what to share'),children:[
    for(final name in BacyGoogle.scopes.keys)CheckboxListTile(value:selected.contains(name),onChanged:busy?null:(v)=>setState((){if(v==true){selected.add(name);}else{selected.remove(name);}}),title:Text(name),subtitle:granted.contains(name)?const Text('Authorised'):null),
    ]),
    FilledButton(onPressed:busy||!api.configured||selected.isEmpty?null:()=>_run(()async{
      await api.connect(selected.map((s)=>BacyGoogle.scopes[s]!).toList());await _refresh();status=granted.isEmpty?'No access granted.':'Google authorised.';
    }),child:Text(api.account==null?'Connect Google':'Update permissions')),
    if(api.account!=null)TextButton(onPressed:busy?null:()=>_run(()async{await api.disconnect();granted.clear();status='Disconnected.';}),child:const Text('Disconnect')),
    if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)Text(status),
    const SizedBox(height:20),
    for(final name in granted)ListTile(title:Text(name),trailing:const Icon(Icons.chevron_right),onTap:()=>_open(name)),
  ]));
}
class _GoogleDataScreen extends StatefulWidget{
  const _GoogleDataScreen({required this.service});
  final String service;
  @override State<_GoogleDataScreen> createState()=>_GoogleDataScreenState();
}
class _GoogleDataScreenState extends State<_GoogleDataScreen>{
  final api=BacyGoogle.instance;
  final query=TextEditingController(),to=TextEditingController(),subject=TextEditingController(),body=TextEditingController();
  List<Map<String,dynamic>> rows=[];
  bool busy=false;
  String status='',session='';
  Uint8List? preview;
  @override void initState(){super.initState();if(!['Write emails','Photos'].contains(widget.service))_load();}
  @override void dispose(){query.dispose();to.dispose();subject.dispose();body.dispose();super.dispose();}
  Future<void> _run(Future<void> Function() task)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await task();}catch(e){if(mounted)setState(()=>status=e is StateError?e.message.toString():'Request failed.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _load()=>_run(()async{
    final data=await (switch(widget.service){
      'Gmail'=>api.emails(query.text),'Drive'=>api.files(),'Calendar'=>api.events(),
      'Contacts'=>api.people(),'YouTube'=>api.subscriptions(),_=>Future.value(<Map<String,dynamic>>[])});
    if(mounted)setState((){rows=data;status=data.isEmpty?'No results.':'';});
  });
  Future<void> _compose(bool send)async{
    if(to.text.trim().isEmpty||body.text.trim().isEmpty)return;
    if(send){
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Send this email?'),
        content:Text('To: '+to.text+'\nSubject: '+subject.text+'\n\n'+body.text),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Send'))]));
      if(yes!=true||!mounted)return;
    }
    await _run(()async{await api.writeEmail(to.text.trim(),subject.text,body.text,send:send);if(mounted)setState(()=>status=send?'Sent.':'Draft saved in Gmail.');});
  }
  Future<void> _pick()=>_run(()async{
    final data=await api.photoSession();
    final link=Uri.tryParse(data['pickerUri']?.toString()??'');
    final id=data['id'];
    if(link==null||link.scheme!='https'||link.host!='photos.google.com'||id is! String)throw StateError('Invalid photo picker response.');
    if(!mounted)return;setState(()=>session=id);
    if(!await launchUrl(link,mode:LaunchMode.externalApplication))throw StateError('Could not open Google Photos.');
  });
  Future<void> _photos()=>_run(()async{
    final state=await api.photoStatus(session);
    if(state['mediaItemsSet']!=true){if(mounted)setState(()=>status='Finish selecting photos, then tap Check selection.');return;}
    final data=await api.selectedPhotos(session);
    if(mounted)setState((){rows=data;status=data.isEmpty?'No selected items.':'';});
  });
  String _title(Map<String,dynamic> row){
    if(widget.service=='Contacts')return ((row['names'] as List?)?.firstOrNull as Map?)?['displayName']?.toString()??'Contact';
    if(widget.service=='YouTube')return (row['snippet'] as Map?)?['title']?.toString()??'Channel';
    if(widget.service=='Photos')return (row['mediaFile'] as Map?)?['filename']?.toString()??'Media';
    return (row['title']??row['name']??row['summary']??'Item').toString();
  }
  Future<void> _view(Map<String,dynamic> row)=>_run(()async{
    if(widget.service=='Gmail'){
      final value=await api.readEmail(row['id'] as String);
      if(mounted)await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(_title(row)),content:SingleChildScrollView(child:SelectableText(value)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
      return;
    }
    if(widget.service=='Photos'){
      final file=row['mediaFile'] as Map?;
      final base=file?['baseUrl'];
      if(base is! String)throw StateError('Media URL missing.');
      final video=row['type']=='VIDEO';
      final bytes=await api.request(BacyGoogle.photos,Uri.parse(base+(video?'=dv':'=w1200-h1200')),media:true,limit:video?32*1024*1024:8*1024*1024);
      if(!mounted)return;
      if(video){await FilePicker.platform.saveFile(fileName:_title(row),bytes:bytes);setState(()=>status='Video export finished. Check your chosen folder.');}
      else{setState(()=>preview=bytes);}
      return;
    }
    if(widget.service=='Drive'){
      final url=Uri.tryParse(row['webViewLink']?.toString()??'');
      if(url!=null&&url.scheme=='https'&&['drive.google.com','docs.google.com'].contains(url.host)){await launchUrl(url,mode:LaunchMode.externalApplication);return;}
    }
    if(mounted)await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(_title(row)),content:SingleChildScrollView(child:SelectableText(const JsonEncoder.withIndent('  ').convert(row))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));
  });
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.service)),body:ListView(padding:const EdgeInsets.all(18),children:[
    if(widget.service=='Write emails')...[
      TextField(controller:to,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'To')),
      TextField(controller:subject,decoration:const InputDecoration(labelText:'Subject')),
      TextField(controller:body,minLines:5,maxLines:12,decoration:const InputDecoration(labelText:'Message')),
      const SizedBox(height:12),
      OutlinedButton(onPressed:busy?null:()=>_compose(false),child:const Text('Save draft')),
      FilledButton(onPressed:busy?null:()=>_compose(true),child:const Text('Review and send')),
    ]else if(widget.service=='Photos')...[
      FilledButton(onPressed:busy?null:_pick,child:const Text('Choose photos and videos')),
      if(session.isNotEmpty)OutlinedButton(onPressed:busy?null:_photos,child:const Text('Check selection')),
      if(preview!=null)Image.memory(preview!),
    ]else...[
      if(widget.service=='Gmail')TextField(controller:query,decoration:const InputDecoration(labelText:'Search mail'),onSubmitted:(_)=>_load()),
      OutlinedButton(onPressed:busy?null:_load,child:const Text('Refresh')),
    ],
    if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(status)),
    for(final row in rows)ListTile(title:Text(_title(row)),subtitle:row['note']!=null?Text(row['note'].toString()):null,onTap:busy?null:()=>_view(row),trailing:const Icon(Icons.chevron_right)),
  ]));
}
