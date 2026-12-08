import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

class BacyPluginProvider {
  const BacyPluginProvider(this.name,this.description,{this.loginSupported=false});
  final String name,description;
  final bool loginSupported;
  static const catalog=[
    BacyPluginProvider('Supabase','Read-only documentation access',loginSupported:true),
    BacyPluginProvider('Gmail','Email and inbox'),
    BacyPluginProvider('Google Drive','Files and documents'),
    BacyPluginProvider('Google Calendar','Calendar and events'),
    BacyPluginProvider('Google Contacts','People and contacts'),
    BacyPluginProvider('GitHub','Repositories and code'),
    BacyPluginProvider('Cloudflare','Infrastructure'),
    BacyPluginProvider('Lovable','Applications'),
    BacyPluginProvider('Wix','Websites'),
    BacyPluginProvider('HeyGen','Voice and avatars'),
    BacyPluginProvider('Higgsfield','Creative media'),
    BacyPluginProvider('TinyFish','Browser tools'),
  ];
}

/// Supabase advertises dynamic client registration. Keep this grant separate
/// from all other app accounts; never copy or export ChatGPT tokens.
class BacySupabaseLogin {
  static const _storage=FlutterSecureStorage();
  static const _key='bacy_plugin_supabase_oauth_v1';
  static const resourceUrl='https://mcp.supabase.com/mcp?read_only=true&features=docs';
  static const _hosts={'mcp.supabase.com','api.supabase.com','supabase.com'};
  String _random()=>base64Url.encode(List<int>.generate(32,(_)=>Random.secure().nextInt(256))).replaceAll('=','');
  Uri _trusted(Object? value){
    final uri=Uri.tryParse(value is String?value:'');
    if(uri==null||uri.scheme!='https'||uri.port!=443||uri.userInfo.isNotEmpty||
        uri.hasFragment||!_hosts.contains(uri.host))throw StateError('Untrusted Supabase endpoint');
    return uri;
  }
  Future<Map<String,dynamic>> _json(Uri uri,{Map<String,dynamic>? data,Map<String,String>? form})async{
    _trusted(uri.toString());
    final http=HttpClient()..connectionTimeout=const Duration(seconds:15);
    try{
      final req=await http.openUrl(data!=null||form!=null?'POST':'GET',uri).timeout(const Duration(seconds:20));
      req.followRedirects=false;
      req.headers.set(HttpHeaders.acceptHeader,'application/json');
      if(data!=null){req.headers.contentType=ContentType.json;req.write(jsonEncode(data));}
      if(form!=null){req.headers.contentType=ContentType('application','x-www-form-urlencoded');req.write(Uri(queryParameters:form).query);}
      final res=await req.close().timeout(const Duration(seconds:30));
      if(res.statusCode<200||res.statusCode>=300)throw StateError('Provider returned HTTP '+res.statusCode.toString());
      final bytes=<int>[];
      await for(final part in res.timeout(const Duration(seconds:20))){
        bytes.addAll(part);if(bytes.length>262144)throw StateError('Response too large');
      }
      return Map<String,dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);
    }finally{http.close(force:true);}
  }
  Future<Map<String,dynamic>> _metadata()async{
    final resource=_trusted(resourceUrl);
    Map<String,dynamic> pr;
    try{pr=await _json(Uri.https(resource.host,'/.well-known/oauth-protected-resource/mcp'));}
    catch(_){pr=await _json(Uri.https(resource.host,'/.well-known/oauth-protected-resource'));}
    final advertised=_trusted(pr['resource']);
    if(advertised.host!=resource.host||advertised.path!=resource.path)throw StateError('Resource identity mismatch');
    final issuers=pr['authorization_servers'];
    if(issuers is! List||issuers.isEmpty)throw StateError('No authorization server');
    final issuer=_trusted(issuers.first);
    final path=issuer.path=='/'?'':issuer.path;
    final metadata=await _json(Uri.https(issuer.host,'/.well-known/oauth-authorization-server'+path));
    if(metadata['issuer']!=issuer.toString())throw StateError('Issuer mismatch');
    _trusted(metadata['authorization_endpoint']);_trusted(metadata['token_endpoint']);_trusted(metadata['registration_endpoint']);
    final methods=metadata['code_challenge_methods_supported'];
    if(methods is! List||!methods.contains('S256'))throw StateError('Secure PKCE unavailable');
    return {'metadata':metadata,'resource':advertised.toString()};
  }
  Future<Map<String,dynamic>?> saved()async{
    final raw=await _storage.read(key:_key);
    if(raw==null)return null;
    return Map<String,dynamic>.from(jsonDecode(raw) as Map);
  }
  Future<bool> hasGrant()async{
    try{final g=await saved();return g!=null&&g['access_token'] is String;}catch(_){return false;}
  }
  Future<void> connect()async{
    final discovery=await _metadata();
    final metadata=Map<String,dynamic>.from(discovery['metadata'] as Map);
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0,shared:false);
    final redirect='http://127.0.0.1:'+server.port.toString()+'/oauth/callback';
    final state=_random(),verifier=_random();
    final challenge=base64Url.encode(sha256.convert(utf8.encode(verifier)).bytes).replaceAll('=','');
    StreamSubscription<HttpRequest>? subscription;
    final callback=Completer<String>();
    try{
      final registered=await _json(_trusted(metadata['registration_endpoint']),data:{
        'client_name':'BACY 10 Android','redirect_uris':[redirect],
        'grant_types':['authorization_code','refresh_token'],'response_types':['code'],
        'token_endpoint_auth_method':'none','application_type':'native'
      });
      final clientId=registered['client_id'];
      if(clientId is! String||clientId.isEmpty||registered['client_secret']!=null||
         registered['token_endpoint_auth_method']!='none'||
         !(registered['redirect_uris'] is List&&(registered['redirect_uris'] as List).contains(redirect))) {
        throw StateError('Provider did not register a native public client');
      }
      subscription=server.listen((request)async{
        final params=request.uri.queryParameters;
        final valid=request.method=='GET'&&request.uri.path=='/oauth/callback'&&params['state']==state;
        request.response.headers.contentType=ContentType.text;
        if(!valid){request.response.statusCode=400;request.response.write('Invalid callback.');}
        else if(params['code']?.isNotEmpty==true&&!callback.isCompleted){
          request.response.write('Authorisation returned. Go back to BACY 10.');
          callback.complete(params['code']!);
        }else if(params['error']!=null&&!callback.isCompleted){
          request.response.write('Authorisation cancelled. Go back to BACY 10.');
          callback.completeError(StateError('Authorisation was denied'));
        }else{request.response.statusCode=400;request.response.write('Invalid or expired response.');}
        await request.response.close();
      });
      final auth=_trusted(metadata['authorization_endpoint']);
      final uri=auth.replace(queryParameters:{...auth.queryParameters,
        'response_type':'code','client_id':clientId,'redirect_uri':redirect,
        'state':state,'code_challenge':challenge,'code_challenge_method':'S256',
        'resource':discovery['resource'] as String});
      if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw StateError('Could not open sign-in');
      final code=await callback.future.timeout(const Duration(minutes:3));
      final grant=await _json(_trusted(metadata['token_endpoint']),form:{
        'grant_type':'authorization_code','client_id':clientId,'redirect_uri':redirect,
        'code':code,'code_verifier':verifier,'resource':discovery['resource'] as String});
      if(grant['access_token'] is! String||grant['access_token'].toString().isEmpty||
         (grant['token_type']??'').toString().toLowerCase()!='bearer')throw StateError('Invalid grant');
      await _storage.write(key:_key,value:jsonEncode({
        'access_token':grant['access_token'],'refresh_token':grant['refresh_token'],
        'client_id':clientId,'token_endpoint':metadata['token_endpoint'],
        'revocation_endpoint':metadata['revocation_endpoint'],'resource':discovery['resource'],
        'expires_at':grant['expires_in'] is num?
          DateTime.now().millisecondsSinceEpoch+(grant['expires_in'] as num).toInt()*1000:null
      }));
    }finally{await subscription?.cancel();await server.close(force:true);}
  }
  /// Discover actual read-only documentation capabilities using the owner's
  /// Supabase grant. This is not a generic tool execution or credential export.
  Future<List<String>> verifyTools()async{
    final grant=await saved();
    final access=grant?['access_token'];
    if(access is! String||access.isEmpty)throw StateError('Connect Supabase first');
    final expiry=grant?['expires_at'];
    if(expiry is int&&expiry<=DateTime.now().millisecondsSinceEpoch){
      throw StateError('Authorisation expired; sign in again');
    }
    final names=await BacyMcpProbe.tools(_trusted(resourceUrl),access);
    return names.where((name)=>name=='search_docs').toList();
  }
  Future<void> disconnect()async{
    final grant=await saved();
    try{
      final endpoint=grant?['revocation_endpoint'];
      final token=grant?['refresh_token']??grant?['access_token'];
      if(endpoint is String&&token is String){
        try{await _json(_trusted(endpoint),form:{'token':token,'client_id':grant!['client_id'] as String});}
        catch(_){/* Local removal still proceeds; provider revoke is not confirmed. */}
      }
    }finally{await _storage.delete(key:_key);}
  }
}


/// Lists tool metadata only. Never runs a remote tool or follows redirects.
class BacyMcpProbe {
  static Future<List<String>> tools(Uri endpoint,[String access='']) async {
    if(endpoint.scheme!='https'||!endpoint.hasAuthority||endpoint.host.isEmpty||
      endpoint.port!=443||endpoint.userInfo.isNotEmpty||endpoint.hasFragment){
      throw StateError('Use an authorised HTTPS MCP endpoint.');
    }
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    String? session;
    String version='2025-06-18';
    Future<Map<String,dynamic>> call(String method,int? id,Map<String,dynamic> params)async{
      final request=await client.postUrl(endpoint);
      request.followRedirects=false;
      request.headers.contentType=ContentType.json;
      if(access.isNotEmpty)request.headers.set(HttpHeaders.authorizationHeader,'Bearer '+access);
      request.headers.set(HttpHeaders.acceptHeader,'application/json, text/event-stream');
      request.headers.set('MCP-Protocol-Version',version);
      if(session!=null)request.headers.set('Mcp-Session-Id',session!);
      request.write(jsonEncode({'jsonrpc':'2.0','method':method,if(id!=null)'id':id,'params':params}));
      final response=await request.close().timeout(const Duration(seconds:20));
      if(response.statusCode==401||response.statusCode==403)throw StateError('Server needs valid authorisation.');
      if(response.statusCode<200||response.statusCode>=300)throw StateError('Server did not accept the connection.');
      session=response.headers.value('Mcp-Session-Id')??session;
      if(id==null){await response.drain<void>().timeout(const Duration(seconds:20));return {};}
      var data='';
      await for(final chunk in response.transform(utf8.decoder).timeout(const Duration(seconds:20))){
        data+=chunk;
        if(data.length>262144)throw StateError('Response too large');
        if(response.headers.contentType?.mimeType=='text/event-stream'){
          final frames=data.split(RegExp(r'\r?\n\r?\n'));
          for(final frame in frames.take(frames.length-1)){
            final payload=frame.split(RegExp(r'\r?\n')).where((s)=>s.startsWith('data:')).map((s)=>s.substring(5).trimLeft()).join('\n');
            if(payload.isEmpty)continue;
            final message=jsonDecode(payload);
            if(message is Map&&message['id']==id){
              if(message['error']!=null)throw StateError('Provider rejected request');
              return Map<String,dynamic>.from(message['result'] as Map);
            }
          }
          data=frames.last;
        }
      }
      final message=jsonDecode(data) as Map;
      if(message['id']!=id||message['error']!=null)throw StateError('Provider rejected request');
      return Map<String,dynamic>.from(message['result'] as Map);
    }
    try{
      final init=await call('initialize',1,{'protocolVersion':version,'capabilities':<String,dynamic>{},
        'clientInfo':{'name':'BACY 10','version':'0.1.0'}});
      if(init['protocolVersion'] is String)version=init['protocolVersion'] as String;
      await call('notifications/initialized',null,{});
      final tools=await call('tools/list',2,{});
      final list=tools['tools'];
      if(list is! List)throw StateError('No tool list received');
      return list.whereType<Map>().map((t)=>t['name']).whereType<String>().toList();
    }finally{client.close(force:true);}
  }
}
