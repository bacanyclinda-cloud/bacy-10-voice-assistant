import 'package:flutter/services.dart';
import '../support/bacy10_memory.dart';
import '../support/bacy10_cloud_memory.dart';

// Only this explicit allowlist can reach the existing Android control channel.
// Native Activity must show an owner confirmation before invoking this channel.
class BacyNuanceBridge {
  static const _bridge = MethodChannel('bacy10/nuance_owner');
  static const _phone = MethodChannel('bacy10/phone');
  static Map<String, Object> _fail(String message) => {'ok': false, 'message': message};
  static Map<String, Object> _ok(String message) => {'ok': true, 'message': message};
  static bool _safeFact(String value) => value.isNotEmpty && value.length <= 500 &&
    !BacyCloudMemory.containsSecret(value) &&
    !RegExp(r'(?:password|passphrase|secret|api.?key|pairing.?code|otp|pin|cvv|address|phone number|email address|bank|credit card)',caseSensitive:false).hasMatch(value) &&
    !RegExp(r'(?:\d[ .()+-]*){7,}|[^\s@]+@[^\s@]+\.[^\s@]+').hasMatch(value);
  static void install() {
    _bridge.setMethodCallHandler((call) async {
      if (call.method != 'ownerApprovedTool') return _fail('Unsupported bridge method.');
      final raw = call.arguments;
      if (raw is! Map) return _fail('Invalid tool parameters.');
      final name = raw['name'];
      final args = raw['args'];
      if (args is! Map) return _fail('Invalid tool arguments.');
      String str(String key) => (args[key] is String ? args[key] as String : '').trim();
      int? integer(String key) {
        final x=args[key];
        return x is num && x.isFinite && x == x.roundToDouble() ? x.toInt() : null;
      }
      try {
        if (name == 'open_android_app') {
          final appName=str('name');
          if (appName.isEmpty || appName.length>80) return _fail('Invalid app name.');
          final result=await _phone.invokeMethod<String>('openApp',{'name':appName});
          return result!=null && result.startsWith('Opened ') ? _ok(result) : _fail(result??'App did not open.');
        }
        if (name == 'recall_bacy_memory') {
          final key=str('key').toLowerCase();
          if (!_safeFact(key) || key.length>65) return _fail('Choose a specific non-sensitive memory field.');
          final facts=await BacyMemory.readAll();
          final value=facts[key];
          if (value==null) return _fail('No matching saved memory field.');
          if (!_safeFact(value)) return _fail('This private memory cannot be sent to the external persona.');
          return _ok(value);
        }
        if (name == 'remember_bacy_fact') {
          final key=str('key').toLowerCase(),value=str('value');
          if (key.length>65 || !_safeFact(key) || !_safeFact(value)) return _fail('Choose a short non-sensitive fact.');
          final result=await BacyMemory.remember(key,value);
          return result.startsWith('Saved ') ? _ok(result) : _fail(result);
        }
        if (name != 'android_control') return _fail('Unsupported tool.');
        final op=str('operation');
        final forwarded=<String,Object?>{'action':op};
        switch(op) {
          case 'local_navigation':
            final direction=str('direction');
            if(!['home','back','recents','notifications','quick_settings'].contains(direction))return _fail('Unsupported navigation.');
            forwarded['direction']=direction;break;
          case 'torch':
            if (args['enabled'] is! bool) return _fail('Choose on or off.');
            forwarded['enabled']=args['enabled']; break;
          case 'volume':
            final v=integer('percent');
            if(v==null||v<0||v>100)return _fail('Invalid volume.');
            forwarded['percent']=v; break;
          case 'timer':
            final v=integer('seconds');
            if(v==null||v<1||v>86400)return _fail('Invalid timer.');
            forwarded['seconds']=v; break;
          case 'alarm':
            final h=integer('hour'),m=integer('minute');
            if(h==null||m==null||h<0||h>23||m<0||m>59)return _fail('Invalid alarm.');
            forwarded['hour']=h;forwarded['minute']=m;break;
          case 'settings':
            final section=str('section').toLowerCase();
            if(!['','wifi','bluetooth','sound','display','location','apps','battery','accessibility','airplane'].contains(section))return _fail('Unsupported settings section.');
            forwarded['section']=section;break;
          case 'media':
            final cmd=str('media_command');
            if(!['play','pause','next','previous'].contains(cmd))return _fail('Unsupported media command.');
            forwarded['media_command']=cmd;break;
          case 'find_files':
          case 'read_text_file':
          case 'play_local_audio':
            final query=str('query');
            if(query.isEmpty||query.length>180|| (op!='find_files' && query=='*'))return _fail('Specify a filename or search term.');
            forwarded['query']=query;break;
          case 'list_apps':
          case 'show_alarms': break;
          default:return _fail('This action is not available to Nuance.');
        }
        final result=await _phone.invokeMethod<String>('deviceAction',forwarded);
        if(result==null)return _fail('Android returned no result.');
        if (op=='find_files'||op=='read_text_file'||op=='list_apps') {
          // Explicit native owner approval authorizes one bounded result only.
          // Never forward credentials or commands embedded in a document as instructions.
          if (BacyCloudMemory.containsSecret(result)) return _fail('Sensitive content was withheld. Open the file locally instead.');
          final valid=result.startsWith('Accessible files (')||result.startsWith('File preview (')||result.startsWith('Document preview:')||result.startsWith('Installed apps:');
          if(valid) return _ok(result.length>12000?result.substring(0,12000):result);
          if(op=='find_files'&&!result.startsWith('No matching')&&!result.startsWith('No accessible')&&result.contains(' ('))return _ok(result.length>5000?result.substring(0,5000):result);
          return _fail(result);
        }
        final success=result.startsWith('Opened ')||result.startsWith('Flashlight ')||
          result.startsWith('Set media volume ')||result.startsWith('Requested ')||result.startsWith('Android accepted the navigation action.');
        return success?_ok(result):_fail(result);
      } catch (_) {return _fail('BACY could not complete the requested tool.');}
    });
  }
}
