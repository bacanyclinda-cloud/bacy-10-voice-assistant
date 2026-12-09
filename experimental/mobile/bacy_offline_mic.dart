import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

String _recognize(String root, Float32List samples){
  sherpa.initBindings();
  final recognizer=sherpa.OfflineRecognizer(sherpa.OfflineRecognizerConfig(
    model:sherpa.OfflineModelConfig(
      whisper:sherpa.OfflineWhisperModelConfig(
        encoder:root+'/tiny.en-encoder.int8.onnx',
        decoder:root+'/tiny.en-decoder.int8.onnx',
      ),
      tokens:root+'/tiny.en-tokens.txt',modelType:'whisper',numThreads:2,debug:false,provider:'cpu',
    ),
  ));
  final stream=recognizer.createStream();
  try{
    stream.acceptWaveform(samples:samples,sampleRate:16000);
    recognizer.decode(stream);
    return recognizer.getResult(stream).text.trim();
  }finally{stream.free();recognizer.free();}
}

Future<String> _recognizeOffThread((String, Float32List) request) =>
    Isolate.run(()=>_recognize(request.$1,request.$2));

class BacyOfflineMic {
  final _record=AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  final _bytes=BytesBuilder(copy:true);
  Future<String>? _assets;
  bool _active=false,_closed=false;
  Future<String> _prepare()async{
    final dir=await getApplicationSupportDirectory();
    final root=Directory(dir.path+'/bacy-asr-tiny-en-v1');
    await root.create(recursive:true);
    for(final name in ['tiny.en-encoder.int8.onnx','tiny.en-decoder.int8.onnx','tiny.en-tokens.txt']){
      final target=File(root.path+'/'+name);
      if(await target.exists()&&await target.length()>0)continue;
      final data=await rootBundle.load('assets/bacy_asr/'+name);
      final tmp=File(target.path+'.part');
      await tmp.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),flush:true);
      await tmp.rename(target.path);
    }
    return root.path;
  }
  Future<void> start({void Function(Uint8List)? onAudio})async{
    if(_closed||_active)throw StateError('Microphone unavailable.');
    if(!await _record.hasPermission())throw StateError('Microphone permission is required.');
    _bytes.clear();
    final stream=await _record.startStream(const RecordConfig(encoder:AudioEncoder.pcm16bits,sampleRate:16000,numChannels:1));
    _active=true;
    _subscription=stream.listen((data){
      if(_active&&_bytes.length+data.length<=16000*2*30){_bytes.add(data);onAudio?.call(data);}
    });
  }
  Future<String> stop()async{
    if(!_active)return '';
    _active=false;
    try{
      await _record.stop();
      await _subscription?.cancel();
      _subscription=null;
      final bytes=_bytes.takeBytes();
      if(bytes.length<3200)return '';
      final pcm=ByteData.sublistView(bytes);
      final samples=Float32List(bytes.length~/2);
      for(var i=0;i<samples.length;i++){
        samples[i]=pcm.getInt16(i*2,Endian.little)/32768.0;
      }
      final preparing=_assets??=_prepare();
      String root;
      try{root=await preparing;}
      catch(_){if(identical(_assets,preparing))_assets=null;rethrow;}
      return await _recognizeOffThread((root,samples));
    }finally{
      _active=false;
      await _subscription?.cancel();_subscription=null;_bytes.clear();
    }
  }
  Future<void> cancel()async{
    if(!_active)return;
    _active=false;
    try{await _record.stop();}
    finally{await _subscription?.cancel();_subscription=null;_bytes.clear();}
  }
  Future<void> close()async{
    _closed=true;_active=false;
    await _subscription?.cancel();_subscription=null;
    try{await _record.stop();}catch(_){}
    await _record.dispose();_bytes.clear();
  }
}
