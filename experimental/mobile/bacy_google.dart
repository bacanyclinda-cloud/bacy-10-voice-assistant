import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:google_sign_in/google_sign_in.dart';

class BacyGoogle {
  static final instance=BacyGoogle._();
  BacyGoogle._();
  static const clientId=String.fromEnvironment('BACY_GOOGLE_SERVER_CLIENT_ID');
  static const gmail='https://www.googleapis.com/auth/gmail.readonly';
  static const compose='https://www.googleapis.com/auth/gmail.compose';
  static const drive='https://www.googleapis.com/auth/drive.readonly';
  static const calendar='https://www.googleapis.com/auth/calendar.readonly';
  static const contacts='https://www.googleapis.com/auth/contacts.readonly';
  static const photos='https://www.googleapis.com/auth/photospicker.mediaitems.readonly';
  static const youtube='https://www.googleapis.com/auth/youtube.readonly';
  static const scopes={'Gmail':gmail,'Write emails':compose,'Drive':drive,'Calendar':calendar,'Contacts':contacts,'Photos':photos,'YouTube':youtube};
  GoogleSignInAccount? account;
  Future<void>? _initializing;
  bool get configured=>clientId.isNotEmpty;
  Future<void> initialize() async {
    final requested=_initializing??=_initialize();
    try{await requested;}
    catch(_){
      if(identical(_initializing,requested))_initializing=null;
      rethrow;
    }
  }
  Future<void> _initialize()async{
    if(!configured)throw StateError('Google registration is not configured for this build.');
    await GoogleSignIn.instance.initialize(serverClientId:clientId);
    GoogleSignIn.instance.authenticationEvents.listen((event){
      if(event is GoogleSignInAuthenticationEventSignIn)account=event.user;
      if(event is GoogleSignInAuthenticationEventSignOut)account=null;
    },onError:(Object _){});
  }
  Future<void> connect(List<String> scopes)async{
    if(scopes.isEmpty)throw StateError('Choose at least one service.');
    await initialize();
    final user=account??await GoogleSignIn.instance.authenticate(scopeHint:scopes);
    account=user;
    await user.authorizationClient.authorizeScopes(scopes);
  }
  Future<void> restore()async{
    if(!configured)return;
    await initialize();
    if(account!=null)return;
    final pending=GoogleSignIn.instance.attemptLightweightAuthentication();
    if(pending!=null)account=await pending;
  }
  Future<bool> granted(String scope)async{
    final user=account;
    if(user==null)return false;
    try{return await user.authorizationClient.authorizationForScopes([scope])!=null;}catch(_){return false;}
  }
  Future<void> disconnect()async{
    if(configured)await GoogleSignIn.instance.disconnect();
    account=null;
  }
  static const _hosts={'gmail.googleapis.com','www.googleapis.com','people.googleapis.com','photospicker.googleapis.com','youtube.googleapis.com'};
  Future<Uint8List> request(String scope,Uri url,{Map<String,dynamic>? body,String method='GET',int limit=8*1024*1024,bool media=false})async{
    if(url.scheme!='https'||url.port!=443||url.userInfo.isNotEmpty||!(media?url.host=='lh3.googleusercontent.com':_hosts.contains(url.host)))throw StateError('Invalid Google endpoint.');
    final user=account;
    if(user==null)throw StateError('Sign in to Google first.');
    final grant=await user.authorizationClient.authorizationForScopes([scope]);
    if(grant==null)throw StateError('This permission has not been granted.');
    final client=HttpClient()..connectionTimeout=const Duration(seconds:15);
    try{
      final req=await client.openUrl(method,url);
      req.followRedirects=false;
      req.headers.set(HttpHeaders.authorizationHeader,'Bearer '+grant.accessToken);
      if(body!=null){req.headers.contentType=ContentType.json;req.write(jsonEncode(body));}
      final res=await req.close().timeout(const Duration(seconds:30));
      if(res.statusCode<200||res.statusCode>=300)throw StateError('Google returned HTTP '+res.statusCode.toString()+'. Check permissions and API access.');
      final result=BytesBuilder(copy:false);
      await for(final chunk in res.timeout(const Duration(seconds:30))){
        result.add(chunk);
        if(result.length>limit)throw StateError('File exceeds the preview size limit.');
      }
      return result.takeBytes();
    }finally{client.close(force:true);}
  }
  Future<Map<String,dynamic>> json(String scope,Uri url,{Map<String,dynamic>? body,String method='GET'})async{
    final bytes=await request(scope,url,body:body,method:method,limit:2*1024*1024);
    return bytes.isEmpty?{}:Map<String,dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);
  }
  Future<List<Map<String,dynamic>>> list(String scope,Uri url,String field)async{
    final result=await json(scope,url);
    return (result[field] as List? ?? const []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }
  Future<List<Map<String,dynamic>>> emails(String query)async{
    final rows=await list(gmail,Uri.https('gmail.googleapis.com','/gmail/v1/users/me/messages',{'maxResults':'15',if(query.trim().isNotEmpty)'q':query.trim()}),'messages');
    final result=<Map<String,dynamic>>[];
    for(final row in rows){
      final id=row['id'] as String?;
      if(id==null)continue;
      final data=await json(gmail,Uri.https('gmail.googleapis.com','/gmail/v1/users/me/messages/'+Uri.encodeComponent(id),{'format':'metadata'}));
      final headers=((data['payload'] as Map?)?['headers'] as List? ?? const []).whereType<Map>();
      String header(String name)=>headers.where((h)=>h['name'].toString().toLowerCase()==name).firstOrNull?['value']?.toString()??'';
      result.add({'id':id,'title':header('subject'),'note':header('from'),'snippet':data['snippet']??''});
    }
    return result;
  }
  Future<String> readEmail(String id)async{
    final message=await json(gmail,Uri.https('gmail.googleapis.com','/gmail/v1/users/me/messages/'+Uri.encodeComponent(id),{'format':'full'}));
    String extract(Object? part){
      if(part is! Map)return '';
      if(part['mimeType']=='text/plain'){
        final data=(part['body'] as Map?)?['data'];
        if(data is String){try{return utf8.decode(base64Url.decode(base64Url.normalize(data)),allowMalformed:true);}catch(_){}}
      }
      return (part['parts'] as List? ?? const []).map(extract).where((s)=>s.isNotEmpty).join('\n');
    }
    final text=extract(message['payload']);
    return text.isEmpty?(message['snippet']??'No plain-text preview available.').toString():text;
  }
  static String rawEmail(String to,String subject,String body){
    if(to.contains(RegExp(r'[\r\n]'))||subject.contains(RegExp(r'[\r\n]'))||!RegExp(r'^[^@\s,;<>]+@[^@\s,;<>]+\.[^@\s,;<>]+$').hasMatch(to))throw StateError('Enter one valid email address and a single-line subject.');
    return base64Url.encode(utf8.encode('To: '+to+'\r\nSubject: =?UTF-8?B?'+base64Encode(utf8.encode(subject))+'?=\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n'+base64Encode(utf8.encode(body))));
  }
  Future<void> writeEmail(String to,String subject,String body,{required bool send})async{
    final raw=rawEmail(to,subject,body);
    if(send){await json(compose,Uri.https('gmail.googleapis.com','/gmail/v1/users/me/messages/send'),method:'POST',body:{'raw':raw});}
    else{await json(compose,Uri.https('gmail.googleapis.com','/gmail/v1/users/me/drafts'),method:'POST',body:{'message':{'raw':raw}});}
  }
  Future<List<Map<String,dynamic>>> files()=>list(drive,Uri.https('www.googleapis.com','/drive/v3/files',{'q':'trashed = false','pageSize':'50','fields':'files(id,name,mimeType,size,modifiedTime,webViewLink),nextPageToken','orderBy':'modifiedTime desc'}),'files');
  Future<List<Map<String,dynamic>>> events()=>list(calendar,Uri.https('www.googleapis.com','/calendar/v3/calendars/primary/events',{'singleEvents':'true','orderBy':'startTime','timeMin':DateTime.now().toUtc().toIso8601String(),'maxResults':'30'}),'items');
  Future<List<Map<String,dynamic>>> people()=>list(contacts,Uri.https('people.googleapis.com','/v1/people/me/connections',{'pageSize':'50','personFields':'names,emailAddresses,phoneNumbers'}),'connections');
  Future<List<Map<String,dynamic>>> subscriptions()=>list(youtube,Uri.https('youtube.googleapis.com','/youtube/v3/subscriptions',{'part':'snippet','mine':'true','maxResults':'50'}),'items');
  Future<Map<String,dynamic>> photoSession()=>json(photos,Uri.https('photospicker.googleapis.com','/v1/sessions'),method:'POST',body:{});
  Future<Map<String,dynamic>> photoStatus(String id)=>json(photos,Uri.https('photospicker.googleapis.com','/v1/sessions/'+Uri.encodeComponent(id)));
  Future<List<Map<String,dynamic>>> selectedPhotos(String id)=>list(photos,Uri.https('photospicker.googleapis.com','/v1/mediaItems',{'sessionId':id,'pageSize':'50'}),'mediaItems');
}
