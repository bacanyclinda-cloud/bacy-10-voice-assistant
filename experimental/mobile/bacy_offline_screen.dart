import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path_provider/path_provider.dart';
import 'bacy_presence.dart';
import 'bacy_orbit_stage.dart';
import 'bacy_long_memory.dart';
import '../support/bacy10_memory.dart';
import 'chatgpt_plan_voice.dart';
import 'bacy_offline_mic.dart';
import 'bacy_gemma.dart';
import 'bacy_model_restore.dart';
import 'bacy_offline_guard.dart';
import 'bacy_offline_preferences.dart';
import 'bacy_voice_turn.dart';
import 'package:file_picker/file_picker.dart';

class BacyOfflineScreen extends StatefulWidget {
  const BacyOfflineScreen({super.key,this.draft='',this.embedded=false,this.active=true,this.preferredBrain});
  final bool embedded, active;
  final String? preferredBrain;
  final String draft;
  @override
  State<BacyOfflineScreen> createState() => _BacyOfflineScreenState();
}

class _BacyOfflineScreenState extends State<BacyOfflineScreen> with WidgetsBindingObserver {
  static const _size=1117320736;
  static const _digest = '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e';
  static const _storage = FlutterSecureStorage();
  final _memory = BacyOfflineMemory();
  LlamaController? _controller;
  LlamaController get _llama=>_controller??=LlamaController();
  BacyOfflineGuard? _guard;
  bool _recovering=false;
  String? _interruptedVoice;
  final _gemma=BacyGemma();
  bool _usingGemma=false;
  final _voice = ChatGptPlanVoice(useInstalledAndroidVoice:true);
  final _mic=BacyOfflineMic();
  bool _recording=false,_voiceSession=false,_foreground=true;
  int _voiceEpoch=0;
  Timer? _recordLimit,_downloadPoll;
  bool _checkingDownload=false;
  String? _downloadStatus;
  String? _qwenDownloadStatus;
  static const _restoreBuild=bool.fromEnvironment('BACY_ORBIT_RESTORE');
  static const _qwenSeparate=bool.fromEnvironment('BACY_QWEN_SEPARATE');
  static const _qwenDownloads=MethodChannel('bacy10/qwen-download');
  final _composer = TextEditingController();
  final _messages = <Map<String,String>>[];
  File? _model;
  bool _switching=false;
  bool _loading=true,_installed=false,_busy=false,_ready=false,_speaking=true,_disposed=false;
  double? _progress;
  String _status='Checking local model…',_partial='';
  @override
  void initState(){
    super.initState();WidgetsBinding.instance.addObserver(this);_composer.text=widget.draft;unawaited(_init());
    unawaited(_refreshDownload());
    _downloadPoll=Timer.periodic(const Duration(seconds:3),(_) => unawaited(_refreshDownload()));
  }
  Future<void> _refreshDownload() async {
    if(_checkingDownload||!mounted)return;
    _checkingDownload=true;
    try{
      if(_qwenSeparate){
        final qwen=await _qwenDownloads.invokeMapMethod<String,dynamic>('status');
        final bytes=qwen?['bytes'];
        final status=switch(qwen?['state']){
          'pending' => 'Downloading Qwen · ${bytes is int ? (100*bytes/_size).clamp(0,100).floor() : 0}%',
          'ready' => _installed?null:'Qwen downloaded. Tap Open Qwen.',
          'failed' => 'Qwen download stopped. Tap Open Qwen to retry.',
          _ => null,
        };
        if(mounted&&status!=_qwenDownloadStatus)setState(()=>_qwenDownloadStatus=status);
      }
      final state=await _gemma.downloadStatus();
      final bytes=state['bytes'];
      final next=switch(state['state']){
        'pending' => 'Gemma downloading in Android · ${bytes is int ? (100*bytes/BacyGemma.size).clamp(0,100).floor() : 0}%',
        'ready' => 'Gemma downloaded · choose it to verify and open',
        'failed' => 'Gemma download stopped · choose it to retry',
        _ => null,
      };
      if(mounted&&next!=_downloadStatus)setState(()=>_downloadStatus=next);
    } on PlatformException { /* no download status available */ }
      on MissingPluginException { /* desktop widget test */ }
    finally{_checkingDownload=false;}
  }
  Future<bool> _valid(File file) async {
    if(!await file.exists()||await file.length()!=_size)return false;
    return (await sha256.bind(file.openRead()).first).toString()==_digest;
  }
  Future<void> _init() async {
    try {
      final directory=await getApplicationSupportDirectory();
      final folder=Directory('${directory.path}/bacy-offline');
      await folder.create(recursive:true);
      final model=File('${folder.path}/qwen2.5-1.5b-instruct-q4_k_m.gguf');
      _guard=BacyOfflineGuard(File(folder.path+'/native-operation.pending'));
      final interrupted=await _guard!.interrupted();
      final installed=await _valid(model);
      final voiceInterrupted=BacyOfflineGuard.isVoicePhase(interrupted);
      if(voiceInterrupted)await _guard!.finish();
      await _memory.migrate();
      final history=await _memory.recent();
      if(!mounted)return;
      setState((){_model=model;_installed=installed;_messages.addAll(history);
        _recovering=interrupted!=null&&!voiceInterrupted;
        if(voiceInterrupted){_speaking=false;_interruptedVoice=interrupted;}
        _status=_recovering?'The last model operation stopped. Your downloaded files are still here. Choose a model to retry.':(installed?'Opening offline mode…':_qwenSeparate?'Choose Qwen to open a saved model or download it.':'Preparing the included model…');});
    }catch(_){if(mounted)setState(()=>_status='Could not read offline storage.');}
    finally{if(mounted)setState(()=>_loading=false);}
    if(mounted&&_model!=null&&!_recovering){
      if(_restoreBuild&&!_installed&&!await _gemma.installed())return;
      if(widget.preferredBrain!=null){await _applySelectedBrain();return;}
      final advanced=await _storage.read(key:'bacy_preferred_local_model');
      if(!mounted)return;
      if(advanced=='gemma'&&await _gemma.installed()&&mounted){
        await _openGemma();
      }else if(_installed){await _open();}else{await _install();}
    }
  }
  Future<void> _prepareDownloadedQwen() async {
    if(!mounted||_busy||_installed||!widget.active)return;
    setState(()=>_busy=true);
    try{
      final transfer=await _qwenDownloads.invokeMapMethod<String,dynamic>('status');
      final state=transfer?['state'];
      final path=transfer?['path'];
      if(state=='ready'&&path is String){
        final file=File(path);
        if(mounted)setState(()=>_status='Checking the downloaded Qwen model…');
        if(!await _valid(file)){
          if(mounted)setState(()=>_status='Qwen failed its file check. The download was kept.');
          return;
        }
        if(mounted)setState((){_model=file;_installed=true;});
      }else if(state!='pending'&&mounted){
        final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('Download Qwen?'),
          content:const Text('A one-time 1.12 GB Wi-Fi download. After it finishes, Qwen can talk without internet.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Download'))]));
        if(yes==true&&mounted&&widget.active){
          final started=await _qwenDownloads.invokeMapMethod<String,dynamic>('start');
          if(started==null||started['state']=='failed')throw StateError('Download did not start.');
          if(mounted)setState(()=>_status='Qwen is downloading over Wi-Fi. You can leave this screen.');
        }
      }
    }catch(_){
      if(mounted)setState(()=>_status='Could not open Qwen. Check Wi-Fi and free storage.');
    }finally{if(mounted)setState(()=>_busy=false);}
    if(mounted&&_installed&&widget.active&&!_usingGemma)await _open();
  }
  Future<void> _install() async {
    if(_qwenSeparate){await _prepareDownloadedQwen();return;}
    final model=_model;
    if(model==null||_busy||_installed)return;
    setState((){_busy=true;_progress=0;_status='Preparing the included model…';});
    final temp=File(model.path+'.part');
    RandomAccessFile? sink;
    try{
      final manifest=jsonDecode(await rootBundle.loadString('assets/bacy_local/manifest.json')) as Map;
      if(manifest['sha256']!=_digest||manifest['size']!=_size||manifest['parts'] is! int)throw StateError('Invalid bundled manifest');
      final count=manifest['parts'] as int;
      if(count<1||count>150)throw StateError('Invalid bundle');
      sink=await temp.open(mode:FileMode.write);
      var total=0;
      for(var index=0;index<count;index++){
        if(_disposed)throw StateError('Closed');
        final data=await rootBundle.load('assets/bacy_local/part-'+index.toString().padLeft(3,'0')+'.bin');
        final bytes=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);
        total+=bytes.length;
        if(total>_size)throw StateError('Invalid bundle size');
        await sink.writeFrom(bytes);
        if(mounted)setState(()=>_progress=(total/_size).clamp(0.0,1.0).toDouble());
      }
      await sink.flush();
      await sink.close();sink=null;
      if(total!=_size||!await _valid(temp))throw StateError('Model integrity check failed');
      if(_disposed)throw StateError('Closed');
      await temp.rename(model.path);
      if(mounted)setState((){_installed=true;_status='Opening offline mode…';});
    }catch(_){if(mounted)setState(()=>_status='Could not prepare the included model. Free storage space, then retry.');}
    finally{
      await sink?.close();
      if(await temp.exists())await temp.delete();
      if(mounted)setState((){_busy=false;_progress=null;});
    }
    if(mounted&&_installed)await _open();
  }
  Future<void> _open() async {
    final model=_model;
    if(model==null||!_installed||_busy)return;
    setState((){_busy=true;_ready=false;_status='Loading Qwen in compatibility mode…';});
    try{
      await _guard?.begin('Qwen model loading');
      await _llama.loadModel(modelPath:model.path,threads:2,contextSize:2048,gpuLayers:0);
      _recovering=false;
      if(mounted)setState((){_ready=true;_status='Offline · on your device';});
    }catch(_){if(mounted)setState(()=>_status='Qwen could not load. The model was kept. Close other apps, then retry.');}
    finally{await _guard?.finish();if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _openGemma()async{
    if(_busy||_recording||!mounted)return;
    setState((){_busy=true;_ready=false;_status='Loading Gemma 4 E4B…';});
    try{
      await _guard?.begin('Gemma model loading');
      final controller=_controller;
      if(controller!=null){await controller.stop();await controller.dispose();_controller=null;}
      await _gemma.open();
      _recovering=false;
      await _storage.write(key:'bacy_preferred_local_model',value:'gemma');
      if(mounted)setState((){_usingGemma=true;_ready=true;_status='Gemma 4 · offline';});
    }catch(_){
      await _gemma.unload();
      if(mounted)setState((){_usingGemma=false;_status='Gemma could not load. Try Qwen or choose another model.';});
    }finally{await _guard?.finish();if(mounted)setState(()=>_busy=false);}
  }
  @override
  void didUpdateWidget(covariant BacyOfflineScreen oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.active&&!widget.active){
      if(_voiceSession){unawaited(_endVoiceSession());}
      else if(_recording){
        _recordLimit?.cancel();_recording=false;
        unawaited(_mic.cancel().catchError((Object _){}));
      }
    }
    if(widget.active&&widget.preferredBrain!=oldWidget.preferredBrain){
      WidgetsBinding.instance.addPostFrameCallback((_)=>unawaited(_applySelectedBrain()));
    }
  }
  Future<void> _applySelectedBrain() async {
    if(!mounted||_loading||!widget.active||_switching||_busy||_recording||_recovering)return;
    final next=widget.preferredBrain;
    if(next==null||(_ready&&_usingGemma==(next=='gemma')))return;
    _switching=true;
    try{
      if(next=='qwen'){await _chooseBrain('qwen');}
      else{
        final installed=await _gemma.installed();
        if(mounted&&widget.active)await _chooseBrain(installed?'gemma':'download');
      }
    }finally{_switching=false;}
  }
  Future<void> _chooseBrain([String? requested])async{
    if(_busy||_recording||_voiceSession)return;
    final installed=await _gemma.installed();
    if(!mounted)return;
    final choice=requested??await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Padding(
      padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Offline intelligence',style:Theme.of(ctx).textTheme.titleLarge),
        ListTile(title:const Text('Fast · Qwen 1.5B'),subtitle:Text(_qwenSeparate?'One-time Wi-Fi download':'Included with BACY'),onTap:()=>Navigator.pop(ctx,'qwen')),
        ListTile(title:const Text('Smart · Gemma 4 E4B'),subtitle:Text(installed?'Model saved on your phone':'3.66 GB model · one-time setup'),onTap:()=>Navigator.pop(ctx,installed?'gemma':'download')),
        if(_qwenSeparate&&!_installed)ListTile(title:const Text('Import Qwen model file'),subtitle:const Text('Use a copy you already have'),onTap:()=>Navigator.pop(ctx,'restore-qwen')),
        if(!installed)ListTile(title:const Text('Import Gemma model file'),subtitle:const Text('Use a previously downloaded official model'),onTap:()=>Navigator.pop(ctx,'import')),
      ]))));
    if(!mounted||choice==null)return;
    if(choice=='restore-qwen'){await _restoreQwen();return;}
    if(choice=='qwen'){
      if(!_usingGemma&&_ready)return;
      await _guard?.begin('Gemma engine unloading');
      try{await _gemma.unload();}finally{await _guard?.finish();}
      await _storage.write(key:'bacy_preferred_local_model',value:'qwen');
      if(!mounted)return;
      setState((){_usingGemma=false;_ready=false;});
      if(_installed){await _open();}else{await _install();}
      return;
    }
    if(choice=='gemma'){if(!_usingGemma||!_ready)await _openGemma();return;}
    if(choice=='download'){
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Install Gemma 4 E4B?'),
        content:const Text('This downloads 3.66 GB once from the official model repository. Use Wi-Fi and keep at least 6 GB free. You can leave this screen while Android downloads it. No AI subscription is required.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Install'))]));
      if(yes!=true||!mounted)return;
      try{
        await _gemma.enqueueDownload();
        await _refreshDownload();
      }catch(_){if(mounted)setState(()=>_downloadStatus='Could not start Gemma download. Check storage and Wi-Fi.');}
      return;
    }
    setState((){_busy=true;_progress=0;_status='Installing Gemma 4…';});
    var success=false;
    void progress(double value){if(mounted)setState(()=>_progress=value);}
    try{
      if(choice=='import'){
        final result=await FilePicker.platform.pickFiles(type:FileType.any,withData:false,withReadStream:true);
        if(result==null)return;
        final file=result.files.single;
        if(file.size!=BacyGemma.size)throw StateError('Choose the official Gemma E4B model.');
        final stream=file.readStream??(file.path==null?null:File(file.path!).openRead());
        if(stream==null)throw StateError('File unavailable.');
        await _gemma.install(stream,progress);
      }
      success=true;
    }catch(_){if(mounted)setState(()=>_status='Gemma installation failed. Check space, connection and model file.');}
    finally{if(mounted)setState((){_busy=false;_progress=null;});}
    if(success&&mounted)await _openGemma();
  }
  Future<void> _restoreQwen() async {
    final target=_model;
    if(target==null||_busy||_recording||_voiceSession||_installed)return;
    setState((){_busy=true;_progress=0;_status='Choose your saved Qwen file.';});
    String status='No file selected.';
    var restored=false;
    try{
      final selected=await FilePicker.platform.pickFiles(type:FileType.any,withData:false,withReadStream:true);
      if(selected==null)return;
      final file=selected.files.single;
      if(file.size!=_size)throw const FormatException('Wrong Qwen file size');
      final source=file.readStream??(file.path==null?null:File(file.path!).openRead());
      if(source==null)throw const FileSystemException('File unavailable');
      if(mounted)setState(()=>_status='Checking and saving Qwen…');
      await restoreBacyModel(source,target,expectedBytes:_size,expectedSha256:_digest,
        onProgress:(value){if(mounted)setState(()=>_progress=value);});
      restored=true;
      status='Qwen is saved.';
    }on FormatException{
      status='This is not a complete Qwen model. Your original file was not changed.';
    }catch(_){
      status='Could not copy the Qwen model. Check your free storage.';
    }finally{
      if(mounted)setState((){_busy=false;_progress=null;_status=status;if(restored)_installed=true;});
    }
    if(restored&&mounted&&widget.active)await _chooseBrain('qwen');
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed){_foreground=true;return;}
    if(state==AppLifecycleState.paused||state==AppLifecycleState.hidden||state==AppLifecycleState.detached){
      _foreground=false;
      if(_voiceSession)unawaited(_endVoiceSession());
    }
  }
  Future<void> _endVoiceSession({String status='Offline voice ended.'})async{
    _voiceEpoch++;
    _recordLimit?.cancel();
    if(mounted)setState((){_voiceSession=false;_recording=false;_status=status;});
    try{await _mic.cancel();}catch(_){}
    try{await _voice.interrupt();}catch(_){}
  }
  void _setVoice(bool value){
    setState((){_speaking=value;if(value)_interruptedVoice=null;});
  }
  Future<void> _toggleVoiceSession()async{
    if(_voiceSession){await _endVoiceSession();return;}
    if(!_ready||_busy||_recording||!_foreground)return;
    _setVoice(true);
    setState(()=>_voiceSession=true);
    await _listenForVoiceTurn(++_voiceEpoch);
  }
  bool _currentVoice(int epoch)=>mounted&&_foreground&&_voiceSession&&epoch==_voiceEpoch;
  Future<void> _listenForVoiceTurn(int epoch)async{
    if(!_currentVoice(epoch))return;
    final turn=BacyVoiceTurn();
    var ending=false;
    setState((){_busy=true;_status='Opening microphone…';});
    try{
      await _mic.start(onAudio:(pcm){
        if(ending||!_currentVoice(epoch)||!_recording)return;
        final result=turn.add(pcm);
        if(result==BacyVoiceEdge.continueListening)return;
        ending=true;
        unawaited(_finishVoiceTurn(epoch,withSpeech:result==BacyVoiceEdge.endSpeech));
      });
      if(!_currentVoice(epoch)){try{await _mic.cancel();}catch(_){}return;}
      setState((){_recording=true;_status='Listening offline…';});
      _recordLimit=Timer(const Duration(seconds:31),(){
        if(ending||!_currentVoice(epoch))return;
        ending=true;
        unawaited(_finishVoiceTurn(epoch,withSpeech:false));
      });
    }catch(_){
      if(_currentVoice(epoch)){
        await _endVoiceSession();
        if(mounted)setState(()=>_status='Microphone unavailable. Check Android permissions.');
      }
    }finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _finishVoiceTurn(int epoch,{required bool withSpeech})async{
    if(!_currentVoice(epoch))return;
    _recordLimit?.cancel();
    if(!withSpeech){
      await _endVoiceSession();
      if(mounted)setState(()=>_status='No speech heard. Start voice again to continue.');
      return;
    }
    setState((){_recording=false;_busy=true;_status='Transcribing on your device…';});
    var transcript='';
    try{
      await _guard?.begin('Offline speech recognition');
      transcript=await _mic.stop();
    }catch(_){
      if(_currentVoice(epoch))await _endVoiceSession(status:'Offline microphone recognition failed. You can still type.');
    }finally{
      await _guard?.finish();
      if(mounted)setState(()=>_busy=false);
    }
    if(!_currentVoice(epoch))return;
    if(transcript.trim().isEmpty){
      await _endVoiceSession();
      if(mounted)setState(()=>_status='Could not understand that. Start voice to try again.');
      return;
    }
    final spoken=await _send(transcript,epoch);
    if(_currentVoice(epoch)){
      if(spoken){
        // Let the speaker tail settle before re-opening the microphone.
        await Future<void>.delayed(const Duration(milliseconds:220));
        if(_currentVoice(epoch))await _listenForVoiceTurn(epoch);
      }else{
        await _endVoiceSession(status:_status);
      }
    }
  }
  Future<void> _toggleMic()async{
    if(!_ready||_busy)return;
    if(!_recording){
      setState(()=>_busy=true);
      try{
        await _mic.start();
        if(!mounted)return;
        setState((){_recording=true;_status='Listening offline · tap to stop';});
        _recordLimit=Timer(const Duration(seconds:30),(){if(mounted&&_recording)unawaited(_toggleMic());});
      }catch(_){if(mounted)setState(()=>_status='Could not start the microphone. Check permissions.');}
      finally{if(mounted)setState(()=>_busy=false);}
      return;
    }
    _recordLimit?.cancel();
    setState((){_recording=false;_busy=true;_status='Transcribing on your device…';});
    try{
      await _guard?.begin('Offline speech recognition');
      final text=await _mic.stop();
      if(mounted)setState((){
        if(text.isNotEmpty){_composer.text=(_composer.text.trim()+' '+text).trim();_composer.selection=TextSelection.collapsed(offset:_composer.text.length);}
        _status=text.isEmpty?'No speech detected. Try again.':'Review your message, then send.';
      });
    }catch(_){if(mounted)setState(()=>_status='Offline transcription failed. Try again.');}
    finally{await _guard?.finish();if(mounted)setState(()=>_busy=false);}
  }
  Future<bool> _send([String? spokenInput, int? voiceEpoch]) async {
    final input=(spokenInput??_composer.text).trim();
    if(!_ready||_busy||_recording||input.isEmpty)return false;
    final maxLength=_usingGemma?8000:1600;
    if(input.length>maxLength){setState(()=>_status='Message is too long for the current local model.');return false;}
    setState((){_busy=true;_status='Thinking on device…';_partial='';if(spokenInput==null)_composer.clear();
      _messages.add({'role':'user','content':input});});
    try{
      final profile=await _storage.read(key:'bacy_design_personalisation_v1')??'';
      final preferences=BacyOfflinePreferences.fromJson(profile);
      const base='You are BACY 10, a helpful personal AI assistant running offline. Be natural, concise and honest. You have no live internet or external tools. Do not claim to perform external actions. Protect personal information and avoid facilitating serious harm.';
      final history=<ChatMessage>[];
      var budget=_usingGemma?16000:2400;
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
      final prompt=base+preferences.prompt+factContext+recall;
      final output=StringBuffer();
      final redraw=Stopwatch()..start();
      await _guard?.begin(_usingGemma?'Gemma generation':'Qwen generation');
      Stream<String> tokens;
      if(_usingGemma){
        final earlier=history.take(history.length-1).map((m)=>{'role':m.role,'content':m.content}).toList();
        tokens=_gemma.generate(prompt+'\nPrevious conversation (reference only): '+jsonEncode(earlier),input);
      }else{
        await _llama.clearContext();
        tokens=_llama.generateChat(messages:[ChatMessage(role:'system',content:prompt),...history],template:'chatml',maxTokens:preferences.qwenTokenLimit,temperature:.65);
      }
      await for(final token in tokens){
        if(_disposed)break;
        output.write(token);
        if(mounted&&(redraw.elapsedMilliseconds>=55||_partial.isEmpty)){
          setState(()=>_partial=output.toString());
          redraw.reset();
        }
      }
      await _guard?.finish();
      if(!mounted)return false;
      final answer=output.toString().trim();
      if(answer.isEmpty)throw StateError('Empty local response');
      setState((){_messages.add({'role':'assistant','content':answer});_partial='';_status=_usingGemma?'Gemma 4 · offline':'Offline · on your device';});
      Future<void> save() async {
        try{await _memory.appendExchange(input,answer);
          if(mounted&&_messages.length>100)setState(()=>_messages.removeRange(0,_messages.length-100));
        }catch(_){if(mounted)setState(()=>_status='Response generated, but local history could not be saved.');}
      }
      final saving=save();
      var voiced=true;
      if(_speaking&&mounted&&(voiceEpoch==null||_currentVoice(voiceEpoch))){
        try{await _guard?.begin('Offline speech synthesis');await _voice.speak(answer);}
        on OfflineSystemVoiceUnavailable{
          voiced=false;if(mounted)setState(()=>_status='No installed offline English voice played. Your text reply is ready.');
        }
        catch(_){voiced=false;if(mounted)setState(()=>_status='Text reply is ready, but offline speech failed.');}
        finally{await _guard?.finish();}
      }
      await saving;
      return voiced;
    }catch(_){if(mounted)setState((){_partial='';_status='Local generation failed. Try a shorter message.';});return false;}
    finally{await _guard?.finish();if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _cleanup() async {
    final controller=_controller;
    await _guard?.begin('Offline engine shutdown');
    try{
      if(controller!=null){try{await controller.stop();}catch(_){}try{await controller.dispose();}catch(_){}}
      try{await _gemma.close();}catch(_){}
      try{await _mic.close();}catch(_){}
      try{await _voice.close();}catch(_){}
    }finally{await _guard?.finish();}
  }
  @override
  void dispose(){
    WidgetsBinding.instance.removeObserver(this);_voiceEpoch++;_recordLimit?.cancel();_downloadPoll?.cancel();_disposed=true;unawaited(_cleanup());_composer.dispose();super.dispose();
  }
  @override
  Widget build(BuildContext context){
    final theme=Theme.of(context);
    return PopScope(canPop:!_busy&&!_recording,child:Scaffold(
      appBar:AppBar(title:Text(_ready?(_usingGemma?'Gemma · offline':'Qwen · offline'):'Offline'),actions:[
        if(!widget.embedded)IconButton(tooltip:_voiceSession?'End hands-free offline voice':'Start hands-free offline voice',
          onPressed:_voiceSession||(_ready&&!_busy&&!_recording)?_toggleVoiceSession:null,
          icon:Icon(_voiceSession?Icons.call_end_outlined:Icons.record_voice_over_outlined)),
        IconButton(tooltip:widget.embedded?'Offline model options':'Choose offline brain',onPressed:_busy||_recording||_loading?null:_chooseBrain,icon:const Icon(Icons.psychology_outlined)),
        IconButton(tooltip:_speaking?'Mute local voice':'Enable local voice',onPressed:_busy?null:()=>_setVoice(!_speaking),
          icon:Icon(_speaking?Icons.volume_up_outlined:Icons.volume_off_outlined)),
      ]),
      body:SafeArea(child:Column(children:[
        Padding(padding:const EdgeInsets.all(12),child:Text(_status,textAlign:TextAlign.center)),
        if(_interruptedVoice!=null)
          const Text('Voice stopped last time. Try typing first; tap the speaker to retry voice.',textAlign:TextAlign.center),
        if(_qwenSeparate&&!_installed&&!_usingGemma&&widget.preferredBrain!='gemma')
        TextButton(onPressed:_busy?null:()=>_chooseBrain('qwen'),
          child:Text(_qwenDownloadStatus??'Open Qwen')),
      if(_downloadStatus!=null)Text(_downloadStatus!,textAlign:TextAlign.center),
        if(_busy||_loading)LinearProgressIndicator(value:_progress),
        Expanded(child:!_ready?Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            if(widget.embedded)const SizedBox.square(dimension:220,child:BacyOrbitStage())
            else const SizedBox(width:250,height:90,child:BacyPresence(animate:false)),
            Text('Offline mode',style:theme.textTheme.headlineSmall,textAlign:TextAlign.center),
            const SizedBox(height:12),Text(_restoreBuild?'Import a saved model. You don’t need to download it again.':'Use saved models without internet. Switch to online mode for cloud tools.',textAlign:TextAlign.center),
            const SizedBox(height:20),
            if(!_loading&&_restoreBuild)FilledButton(onPressed:_busy?null:_chooseBrain,child:const Text('Open or import a model')),
            if(!_loading&&!_restoreBuild)FilledButton(onPressed:_busy?null:(_installed?_open:_install),
              child:Text(_installed?'Open offline mode':'Prepare included model')),
          ]))):widget.embedded&&_messages.isEmpty&&_partial.isEmpty
          ? Center(child:LayoutBuilder(builder:(context,limits)=>SizedBox.square(
            dimension:limits.biggest.shortestSide.clamp(0,320).toDouble(),
            child:BacyOrbitStage(active:_recording,energy:_recording ? .45 : 0))))
          :ListView.builder(reverse:true,padding:const EdgeInsets.all(18),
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
          if(widget.embedded)IconButton(tooltip:_voiceSession?'End voice':'Hands-free voice',
            onPressed:_voiceSession||(!_busy&&!_recording)?_toggleVoiceSession:null,
            icon:Icon(_voiceSession?Icons.call_end_outlined:Icons.call_outlined)),
          Expanded(child:TextField(controller:_composer,enabled:!_busy,maxLines:4,minLines:1,
            maxLength:_usingGemma?8000:1600,decoration:const InputDecoration(hintText:'Ask offline',counterText:''))),
          IconButton(onPressed:_busy||_voiceSession?null:_toggleMic,tooltip:_recording?'Stop recording':'Speak offline',icon:Icon(_recording?Icons.stop_circle_outlined:Icons.mic_none_rounded)),
          IconButton.filled(onPressed:_busy||_recording||_voiceSession?null:()=>_send(),tooltip:'Send offline message',icon:const Icon(Icons.arrow_upward_rounded)),
        ])),
      ])),
    ));
  }
}
