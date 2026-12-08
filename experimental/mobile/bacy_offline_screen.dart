import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path_provider/path_provider.dart';
import 'bacy_presence.dart';
import 'bacy_long_memory.dart';
import '../support/bacy10_memory.dart';
import 'chatgpt_plan_voice.dart';

class BacyOfflineScreen extends StatefulWidget {
  const BacyOfflineScreen({super.key});
  @override
  State<BacyOfflineScreen> createState() => _BacyOfflineScreenState();
}

class _BacyOfflineScreenState extends State<BacyOfflineScreen> {
  static const _url = 'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf';
  static const _digest = '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e';
  static const _storage = FlutterSecureStorage();
  final _memory = BacyOfflineMemory();
  final _llama = LlamaController();
  final _voice = ChatGptPlanVoice();
  final _composer = TextEditingController();
  final _messages = <Map<String,String>>[];
  HttpClient? _download;
  File? _model;
  bool _loading=true,_installed=false,_busy=false,_ready=false,_speaking=true,_disposed=false;
  double? _progress;
  String _status='Checking local model…',_partial='';
  @override
  void initState(){super.initState();unawaited(_init());}
  Future<bool> _valid(File file) async {
    if(!await file.exists())return false;
    return (await sha256.bind(file.openRead()).first).toString()==_digest;
  }
  Future<void> _init() async {
    try {
      final directory=await getApplicationSupportDirectory();
      final folder=Directory('${directory.path}/bacy-offline');
      await folder.create(recursive:true);
      final model=File('${folder.path}/qwen2.5-1.5b-instruct-q4_k_m.gguf');
      final installed=await _valid(model);
      await _memory.migrate();
      final history=await _memory.recent();
      if(!mounted)return;
      setState((){_model=model;_installed=installed;_messages.addAll(history);
        _status=installed?'Model installed. Open offline brain.':'Install the local model once using Wi-Fi.';});
    }catch(_){if(mounted)setState(()=>_status='Could not read offline storage.');}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _install() async {
    final model=_model;
    if(model==null||_busy||_installed)return;
    setState((){_busy=true;_progress=0;_status='Downloading verified model…';});
    final temp=File('${model.path}.part');
    final http=HttpClient()..connectionTimeout=const Duration(seconds:30);
    _download=http;
    IOSink? sink;
    try{
      final request=await http.getUrl(Uri.parse(_url));
      final response=await request.close().timeout(const Duration(minutes:1));
      if(response.statusCode!=200)throw StateError('Download failed');
      final total=response.contentLength;
      if(total>1300000000)throw StateError('Unexpected model size');
      sink=temp.openWrite();
      var bytes=0;
      var last=0;
      await for(final chunk in response.timeout(const Duration(minutes:2))){
        if(_disposed)throw StateError('Closed');
        bytes+=chunk.length;
        if(bytes>1300000000)throw StateError('Unexpected model size');
        sink.add(chunk);
        if(bytes-last>4*1024*1024){
          await sink.flush();last=bytes;
          if(mounted)setState(()=>_progress=total>0?(bytes/total).clamp(0.0,1.0).toDouble():null);
        }
      }
      await sink.flush();await sink.close();sink=null;
      if(mounted)setState((){_progress=null;_status='Verifying model integrity…';});
      if(!await _valid(temp))throw StateError('Model integrity check failed');
      if(_disposed)throw StateError('Closed');
      await temp.rename(model.path);
      if(mounted)setState((){_installed=true;_status='Model installed. Opening offline brain…';});
    }catch(_){if(mounted)setState(()=>_status='Download interrupted or verification failed. Check storage and connection, then retry.');}
    finally{
      await sink?.close();
      if(await temp.exists())await temp.delete();
      http.close(force:true);_download=null;
      if(mounted)setState((){_busy=false;_progress=null;});
    }
    if(mounted&&_installed)await _open();
  }
  Future<void> _open() async {
    final model=_model;
    if(model==null||!_installed||_busy)return;
    setState((){_busy=true;_status='Loading local intelligence…';});
    try{
      await _llama.loadModel(modelPath:model.path,threads:4,contextSize:4096,gpuLayers:0);
      if(mounted)setState((){_ready=true;_status='Offline · on your device';});
    }catch(_){if(mounted)setState(()=>_status='Could not load the model. Close other apps and retry.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _send() async {
    final input=_composer.text.trim();
    if(!_ready||_busy||input.isEmpty)return;
    if(input.length>1600){setState(()=>_status='Keep offline messages under 1,600 characters.');return;}
    setState((){_busy=true;_status='Thinking on device…';_partial='';_composer.clear();
      _messages.add({'role':'user','content':input});});
    try{
      final profile=await _storage.read(key:'bacy_design_personalisation_v1')??'';
      const base='You are BACY 10, a helpful personal AI assistant running offline. Be natural, concise and honest. You have no live internet or external tools. Do not claim to perform external actions. Protect personal information and avoid facilitating serious harm.';
      final history=<ChatMessage>[];
      var budget=4000;
      for(final m in _messages.reversed){
        final content=m['content']??'';
        if(content.length>budget)break;
        history.insert(0,ChatMessage(role:m['role']??'user',content:content));
        budget-=content.length;
      }
      final recent=history.map((m)=>{'role':m.role,'content':m.content}).toList();
      final recall=await _memory.recall(input,recent);
      final facts=await BacyMemory.readLocal();
      final factContext=BacyRecall.context(input,facts.entries.map((e)=>{'role':'fact','content':'${e.key}: ${e.value}'}),budget:650,limit:3);
      final prompt=base+(profile.isEmpty?'':' Owner communication preferences: '+BacyRecall.clip(profile,500))+factContext+recall;
      final output=StringBuffer();
      await _llama.clearContext();
      await for(final token in _llama.generateChat(messages:[ChatMessage(role:'system',content:prompt),...history],
        template:'chatml',maxTokens:512,temperature:.65)){
        if(_disposed)break;
        output.write(token);
        if(mounted)setState(()=>_partial=output.toString());
      }
      if(!mounted)return;
      final answer=output.toString().trim();
      if(answer.isEmpty)throw StateError('Empty local response');
      setState((){_messages.add({'role':'assistant','content':answer});_partial='';_status='Offline · on your device';});
      try{await _memory.appendExchange(input,answer);
        if(mounted&&_messages.length>100)setState(()=>_messages.removeRange(0,_messages.length-100));
      }catch(_){if(mounted)setState(()=>_status='Response generated, but local history could not be saved.');}
      if(_speaking&&mounted){
        try{await _voice.speak(answer);}catch(_){if(mounted)setState(()=>_status='Text generated; local speech failed.');}
      }
    }catch(_){if(mounted)setState((){_partial='';_status='Local generation failed. Try a shorter message.';});}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _cleanup() async {
    try{await _llama.stop();}catch(_){}
    try{await _llama.dispose();}catch(_){}
    await _voice.close();
  }
  @override
  void dispose(){
    _disposed=true;_download?.close(force:true);unawaited(_cleanup());_composer.dispose();super.dispose();
  }
  @override
  Widget build(BuildContext context){
    final theme=Theme.of(context);
    return PopScope(canPop:!_busy,child:Scaffold(
      appBar:AppBar(title:const Text('BACY 10 · Offline'),actions:[
        IconButton(tooltip:_speaking?'Mute local voice':'Enable local voice',onPressed:_busy?null:()=>setState(()=>_speaking=!_speaking),
          icon:Icon(_speaking?Icons.volume_up_outlined:Icons.volume_off_outlined)),
      ]),
      body:SafeArea(child:Column(children:[
        Padding(padding:const EdgeInsets.all(12),child:Text(_status,textAlign:TextAlign.center)),
        if(_busy||_loading)LinearProgressIndicator(value:_progress),
        Expanded(child:!_ready?Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            const SizedBox(width:220,height:220,child:BacyPresence()),
            Text('Your private offline brain',style:theme.textTheme.headlineSmall,textAlign:TextAlign.center),
            const SizedBox(height:12),const Text('Qwen 2.5 1.5B · approximately 1.12 GB one-time download. Local text and Kokoro speech work without a subscription or internet after installation. Cloud tools are unavailable offline.',textAlign:TextAlign.center),
            const SizedBox(height:20),
            if(!_loading)FilledButton(onPressed:_busy?null:(_installed?_open:_install),
              child:Text(_installed?'Open offline brain':'Install offline model')),
            if(_download!=null)TextButton(onPressed:()=>_download?.close(force:true),child:const Text('Cancel download')),
          ]))):ListView.builder(reverse:true,padding:const EdgeInsets.all(18),
          itemCount:_messages.length+(_partial.isEmpty?0:1),itemBuilder:(ctx,i){
            if(i==0&&_partial.isNotEmpty)return Padding(padding:const EdgeInsets.all(12),child:Text(_partial));
            final index=_messages.length-1-i+(_partial.isEmpty?0:1);
            final m=_messages[index];final user=m['role']=='user';
            return Align(alignment:user?Alignment.centerRight:Alignment.centerLeft,child:Container(
              margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(14),
              decoration:BoxDecoration(color:user?theme.colorScheme.surfaceContainerHigh:Colors.transparent,
                borderRadius:BorderRadius.circular(18)),child:SelectableText(m['content']??'')));
          })),
        if(_ready)Padding(padding:const EdgeInsets.all(12),child:Row(children:[
          Expanded(child:TextField(controller:_composer,enabled:!_busy,maxLines:4,minLines:1,
            maxLength:1600,decoration:const InputDecoration(hintText:'Message BACY offline',counterText:''))),
          IconButton.filled(onPressed:_busy?null:_send,tooltip:'Send offline message',icon:const Icon(Icons.arrow_upward_rounded)),
        ])),
      ])),
    ));
  }
}
