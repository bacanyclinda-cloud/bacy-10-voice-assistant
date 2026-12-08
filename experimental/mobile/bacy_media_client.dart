import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../support/bacy10_provider_settings.dart';

class BacyMedia {
  final Uint8List bytes;
  final String mime;
  const BacyMedia(this.bytes,this.mime);
  String get extension=>mime=='video/mp4'?'mp4':mime=='image/jpeg'?'jpg':'png';
}
class BacyMediaClient {
  static const host='generativelanguage.googleapis.com';
  static const imageModel='gemini-3.1-flash-image';
  static const videoModel='gemini-omni-1.2-flash';
  Future<bool> configured()async=>(await BacyProviderSettings.read('gemini_api_key')).isNotEmpty;
  Future<Map<String,dynamic>> _post(String path,Map<String,dynamic> payload)async{
    final key=await BacyProviderSettings.read('gemini_api_key');
    if(key.isEmpty)throw StateError('Connect Gemini in BACY provider settings first.');
    final client=HttpClient()..connectionTimeout=const Duration(seconds:20);
    try{
      final request=await client.postUrl(Uri.https(host,path));
      request.followRedirects=false;
      request.headers.contentType=ContentType.json;
      request.headers.set('x-goog-api-key',key);
      request.write(jsonEncode(payload));
      final response=await request.close().timeout(const Duration(minutes:6));
      if(response.statusCode<200||response.statusCode>=300)throw StateError('Provider returned HTTP '+response.statusCode.toString()+'. Check model access and quota.');
      final buffer=BytesBuilder(copy:false);
      await for(final chunk in response.timeout(const Duration(seconds:45))){
        buffer.add(chunk);
        if(buffer.length>40*1024*1024)throw StateError('Media response exceeds device limit.');
      }
      return Map<String,dynamic>.from(jsonDecode(utf8.decode(buffer.takeBytes())) as Map);
    }finally{client.close(force:true);}
  }
  BacyMedia _decode(Object? data,Object? mime){
    if(data is! String||!const ['image/png','image/jpeg','video/mp4'].contains(mime))
      throw StateError('No supported media output returned.');
    final bytes=base64Decode(data);
    if(bytes.isEmpty||bytes.length>30*1024*1024)throw StateError('Invalid output size.');
    return BacyMedia(bytes,mime as String);
  }
  Future<BacyMedia> image(String prompt,{BacyMedia? reference})async{
    final data=await _post('/v1beta/models/'+imageModel+':generateContent',{
      'contents':[{'role':'user','parts':[
        {'text':prompt},
        if(reference!=null){'inlineData':{'mimeType':reference.mime,'data':base64Encode(reference.bytes)}}
      ]}],
      'generationConfig':{'responseModalities':['TEXT','IMAGE']}
    });
    for(final candidate in (data['candidates'] as List? ?? const []).whereType<Map>()){
      final content=candidate['content'];
      if(content is! Map)continue;
      for(final part in (content['parts'] as List? ?? const []).whereType<Map>()){
        final inline=part['inlineData']??part['inline_data'];
        if(inline is Map)return _decode(inline['data'],inline['mimeType']??inline['mime_type']);
      }
    }
    throw StateError('The provider did not return an image.');
  }
  Future<BacyMedia> video(String prompt,{bool portrait=false})async{
    final data=await _post('/v1beta/interactions',{
      'model':videoModel,'input':prompt,
      'response_format':{'type':'video','duration':'6s','resolution':'360p','aspect_ratio':portrait?'9:16':'16:9','delivery':'inline'}
    });
    if(data['status']!='completed')throw StateError('The video request did not return a completed result. Check your provider activity before retrying.');
    for(final step in (data['steps'] as List? ?? const []).whereType<Map>()){
      if(step['type']!='model_output')continue;
      for(final part in (step['content'] as List? ?? const []).whereType<Map>()){
        if(part['type']=='video')return _decode(part['data'],part['mime_type']);
      }
    }
    throw StateError('The provider did not return a downloadable video.');
  }
}
