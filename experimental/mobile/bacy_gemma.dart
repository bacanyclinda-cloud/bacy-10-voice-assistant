// Optional larger local model; no cloud inference and no third-party credentials.
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert_lm/flutter_litert_lm.dart';
import 'package:path_provider/path_provider.dart';

class BacyGemma {
  static const modelName='Gemma 4 E4B';
  static const size=3659530240;
  static const digest='0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0';
  static const _downloads = MethodChannel('bacy10/model-download');
  LiteLmEngine? _engine;
  bool _closed=false;
  Future<File> modelFile()async{
    final root=await getApplicationSupportDirectory();
    return File(root.path+'/bacy-gemma/gemma-4-E4B-it.litertlm');
  }
  Future<Map<String,dynamic>> downloadStatus() async {
    if (!Platform.isAndroid) return const {'state':'none'};
    return await _downloads.invokeMapMethod<String,dynamic>('status') ?? const {'state':'none'};
  }
  Future<void> enqueueDownload() async {
    final status=await _downloads.invokeMapMethod<String,dynamic>('start');
    if (status==null || status['state']=='failed') throw StateError('Download failed to start.');
  }
  Future<File?> _downloaded() async {
    final status=await downloadStatus();
    final path=status['path'];
    return status['state']=='ready' && path is String ? File(path) : null;
  }
  Future<bool> _rightSize(File f) async => await f.exists() && await f.length()==size;
  Future<bool> installed() async {
    if(await _rightSize(await modelFile())) return true;
    try {
      final downloaded=await _downloaded();
      return downloaded!=null && await _rightSize(downloaded);
    } on PlatformException { return false; }
      on MissingPluginException { return false; }
  }
  Future<bool> verify(File file)async{
    return await file.exists()&&await file.length()==size&&(await sha256.bind(file.openRead()).first).toString()==digest;
  }
  Future<void> install(Stream<List<int>> bytes,void Function(double) progress)async{
    final target=await modelFile();
    await target.parent.create(recursive:true);
    final temp=File(target.path+'.part');
    final sink=temp.openWrite();
    var total=0;
    try{
      await for(final chunk in bytes){
        if(_closed)throw StateError('Installation cancelled.');
        total+=chunk.length;
        if(total>size)throw StateError('Model file is too large.');
        sink.add(chunk);
        await sink.flush();
        progress(total/size);
      }
      await sink.close();
      if(!await verify(temp))throw StateError('Model integrity verification failed.');
      if(_closed)throw StateError('Installation cancelled.');
      await temp.rename(target.path);
    }finally{
      await sink.close();
      if(await temp.exists())await temp.delete();
    }
  }
  Future<void> open()async{
    if(_closed)throw StateError('Engine closed.');
    if(_engine!=null)return;
    final local=await modelFile();
    var file=local;
    if(!await verify(local)){
      final downloaded=await _downloaded();
      if(downloaded==null)throw StateError('Gemma model missing or damaged.');
      if(!await verify(downloaded)){
        await _downloads.invokeMethod<void>('discard');
        throw StateError('Gemma download failed verification; retry the download.');
      }
      file=downloaded;
    }
    if(_closed)throw StateError('Engine closed.');
    final cache=Directory(local.parent.path+'/cache');
    await cache.create(recursive:true);
    final engine=await LiteLmEngine.create(LiteLmEngineConfig(modelPath:file.path,backend:LiteLmBackend.cpu,cacheDir:cache.path));
    if(_closed){await engine.dispose();throw StateError('Engine closed.');}
    _engine=engine;
  }
  Stream<String> generate(String system,String user)async*{
    final engine=_engine;
    if(engine==null||_closed)throw StateError('Gemma is not loaded.');
    final conversation=await engine.createConversation(LiteLmConversationConfig(systemInstruction:system,
      samplerConfig:const LiteLmSamplerConfig(temperature:0.65,topK:40,topP:0.95)));
    try{
      await for(final delta in conversation.sendMessageStream(user)){
        if(_closed)break;
        yield delta.text;
      }
    }finally{await conversation.dispose();}
  }
  Future<void> unload()async{
    final engine=_engine;_engine=null;
    if(engine!=null)await engine.dispose();
  }
  Future<void> close()async{
    _closed=true;
    await unload();
  }
}
