// Optional larger local model; no cloud inference and no third-party credentials.
import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_litert_lm/flutter_litert_lm.dart';
import 'package:path_provider/path_provider.dart';

class BacyGemma {
  static const modelName='Gemma 4 E4B';
  static const size=3659530240;
  static const digest='0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0';
  static final source=Uri.parse('https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm/resolve/28299f30ee4d43294517a4ac93abd6163412f07f/gemma-4-E4B-it.litertlm');
  LiteLmEngine? _engine;
  HttpClient? _download;
  bool _closed=false;
  Future<File> modelFile()async{
    final root=await getApplicationSupportDirectory();
    return File(root.path+'/bacy-gemma/gemma-4-E4B-it.litertlm');
  }
  Future<bool> installed()async{
    final f=await modelFile();
    return await f.exists()&&await f.length()==size;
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
  Future<void> download(void Function(double) progress)async{
    if(_closed)throw StateError('Model installer closed.');
    final client=HttpClient()..connectionTimeout=const Duration(seconds:30);
    _download=client;
    try{
      var url=source;
      for(var hops=0;hops<8;hops++){
        if(url.scheme!='https'||url.port!=443||url.userInfo.isNotEmpty||!(_allowed(url.host)))throw StateError('Untrusted model download endpoint.');
        final req=await client.getUrl(url);
        req.followRedirects=false;
        final res=await req.close().timeout(const Duration(seconds:60));
        if([301,302,303,307,308].contains(res.statusCode)){
          final location=res.headers.value(HttpHeaders.locationHeader);
          await res.drain<void>();
          if(location==null)throw StateError('Invalid model redirect.');
          url=url.resolve(location);
          continue;
        }
        if(res.statusCode!=200)throw StateError('Model download failed.');
        if(res.contentLength>0&&res.contentLength!=size)throw StateError('Unexpected model size.');
        await install(res.timeout(const Duration(seconds:120)),progress);
        return;
      }
      throw StateError('Too many model redirects.');
    }finally{client.close(force:true);_download=null;}
  }
  static bool _allowed(String host)=>host=='huggingface.co'||host.endsWith('.huggingface.co')||host.endsWith('.hf.co')||host.endsWith('.huggingfaceusercontent.com');
  Future<void> open()async{
    final file=await modelFile();
    if(!await verify(file))throw StateError('Gemma model missing or damaged.');
    if(_closed)throw StateError('Engine closed.');
    if(_engine!=null)return;
    final cache=Directory(file.parent.path+'/cache');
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
    _closed=true;_download?.close(force:true);
    await unload();
  }
}
