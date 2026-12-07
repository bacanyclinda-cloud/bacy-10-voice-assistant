import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BacyPhoneCommand {
  static Future<bool> Function()? openMemoryPanel;
  static final ValueNotifier<String> lastAction=ValueNotifier<String>('No phone command yet.');
  static bool running=false;
  static const phone = MethodChannel('bacy10/phone');
  static const assistant = MethodChannel('bacy10/assistant');
  static Future<String> device(String action, [Map<String,Object> args=const {}]) async =>
    await phone.invokeMethod<String>('deviceAction', {'action':action,...args}) ?? 'No Android result.';
  static Future<String> run(String input) async {
    if(running)return 'Another phone command is running.';
    running=true;
    try{
      final result=await _execute(input);
      lastAction.value=result;
      return result;
    }on PlatformException catch(e){
      final result='Android refused the action: ${e.message??e.code}';
      lastAction.value=result;
      return result;
    }catch(e){
      lastAction.value='Phone command failed: $e';
      return lastAction.value;
    }finally{running=false;}
  }
  static Future<String> _execute(String input) async {
    final raw=input.trim().replaceFirst(RegExp(r'^(?:(?:hey )?bacy(?:[ -](?:10|ten))?|bro|mate)[, ]+',caseSensitive:false),'').replaceFirst(RegExp(r'^(?:please |(?:can|could|would|will) you |i want you to )+',caseSensitive:false),'').trim();
    final q=raw.toLowerCase().replaceFirst(RegExp(r'^(?:(?:hey )?bacy(?:[ -](?:10|ten))?|bro)[, ]+'),'')
      .replaceFirst(RegExp(r'^(?:please |(?:can|could|would|will) you |i want you to )+'),'').replaceFirst(RegExp(r'[.!?]+
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:(?:check|show|verify) (?:my |the )?(?:file access|file permissions?|storage access)|(?:are you connected to|can you access|do you have access to) (?:my |the )?files)return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videosreturn device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start|bring up) (?:the )?([a-z0-9 .-]{1,80})
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!.replaceFirst(RegExp(r' (?:app|application))??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'')})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start|bring up) (?:the )?([a-z0-9 .-]{1,80})
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!.replaceFirst(RegExp(r' (?:app|application))??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'')})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start|bring up) (?:the )?([a-z0-9 .-]{1,80})
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!.replaceFirst(RegExp(r' (?:app|application))??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'')})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start|bring up) (?:the )?([a-z0-9 .-]{1,80})
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!.replaceFirst(RegExp(r' (?:app|application))??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'')})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
).firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'').replaceFirst(RegExp(r'(?:,? please| for me| now)
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
),'');
    if(q.isEmpty || RegExp(r"\b(don't|do not|never|cancel|if)\b").hasMatch(q)) return 'No action performed.';
    if(RegExp(r'^(turn|switch) (on|off) (the |my )?(torch|flashlight)$').hasMatch(q) ||
       RegExp(r'^(turn|switch) (the |my )?(torch|flashlight) (on|off)$').hasMatch(q)) {
      return device('torch',{'enabled':RegExp(r'\bon\b').hasMatch(q)});
    }
    if(RegExp(r'^(open|launch) (the )?camera$').hasMatch(q)){
      return await phone.invokeMethod<String>('openCamera',{'selfie':false}) ?? 'No camera result.';
    }
    if(RegExp(r'^(?:open|show|display|bring up|go to) (?:me )?(?:my |the )?memory(?: panel| screen| workspace)?$').hasMatch(q)) {
      if(openMemoryPanel==null)return 'Memory panel is unavailable on this screen.';
      return await openMemoryPanel!()?'Memory panel opened.':'Memory panel could not open.';
    }
    if(RegExp(r'^(?:check|show|verify) (?:my |the )?(?:file access|file permission|file permissions|storage access)$').hasMatch(q))return device('workspace_status');
    if(RegExp(r'^(?:show|list|view|find) (?:me )?(?:my |the )?videos$').hasMatch(q))return device('find_videos');
    final video=RegExp(r'^(?:open|play|view) (?:the )?video (.+)$').firstMatch(raw);
    if(video!=null)return device('open_video',{'query':video[1]!});
    final scroll=RegExp(r'^(?:scroll|swipe) (up|down|left|right)(?: (?:once|a little|please))?$').firstMatch(q);
    if(scroll!=null)return device('screen_scroll',{'direction':scroll[1]!});
    final select=RegExp(r'^(?:tap|click|select) (?:the )?(.{1,80})$').firstMatch(q);
    if(select!=null)return device('screen_select',{'label':select[1]!});
    final type=RegExp(r'^(?:type|enter) (.{1,2000})$',caseSensitive:false).firstMatch(raw);
    if(type!=null)return device('screen_type',{'text':type[1]!});
    final fileAction=RegExp(r'^(edit|delete|remove) (?:the |my )?(?:file )?(.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(fileAction!=null)return device(fileAction[1]!.toLowerCase()=='edit'?'edit_shared_file':'delete_shared_file',{'query':fileAction[2]!});
    final navigation=RegExp(r'^(?:(?:go|open|return|take me|navigate) (?:to (?:the )?)?|press (?:the )?|show (?:the )?)?(home(?: screen)?|back|recent apps|recents|notifications|notification panel|quick settings)(?: button)?$').firstMatch(q);
    if(navigation!=null){
      final target=navigation[1]!;
      final direction=target.startsWith('home')?'home':target=='back'?'back':target=='recents'||target=='recent apps'?'recents':target=='quick settings'?'quick_settings':'notifications';
      return device('local_navigation',{'direction':direction});
    }
    if(RegExp(r'^(?:open|show|go to) (?:the )?(?:phone |android )?settings$').hasMatch(q))return device('settings',{'section':''});
    final alarm=RegExp(r'^set (?:up )?(?:an? )?alarm (?:for |at )?(\d{1,2})(?::(\d{2}))?(?: ?(am|pm))?$').firstMatch(q);
    if(alarm!=null){
      var h=int.parse(alarm[1]!); final m=int.tryParse(alarm[2]??'0')??0;
      final suffix=alarm[3]; if(suffix!=null){if(h<1||h>12)return 'Invalid time.';h=h%12+(suffix=='pm'?12:0);}
      if(h>23||m>59)return 'Invalid time.';
      return device('alarm',{'hour':h,'minute':m});
    }
    final timer=RegExp(r'^set (?:a )?timer (?:for )?(\d+) (second|minute|hour)s?$').firstMatch(q);
    if(timer!=null){
      final seconds=int.parse(timer[1]!)*({'second':1,'minute':60,'hour':3600}[timer[2]]!);
      return device('timer',{'seconds':seconds});
    }
    final volume=RegExp(r'^set (?:the )?volume (?:to )?(\d{1,3})(?: percent|%)?$').firstMatch(q);
    if(volume!=null)return device('volume',{'percent':int.parse(volume[1]!)});
    final search=RegExp(r'^(?:open chrome (?:and )?(?:type |search(?: for )?)|search (?:the web )?for |google )(.+)$',caseSensitive:false).firstMatch(q);
    if(search!=null)return device('website',{'url':Uri.https('www.google.com','/search',{'q':search[1]!}).toString()});
    final find=RegExp(r'^(?:find|search for|show|list) (?:my |the )?files?(?: (.+))?$').firstMatch(q);
    if(find!=null)return device('find_files',{'query':find[1]??'*'});
    final read=RegExp(r'^(?:read|summarize|summarise) (?:my |the )?(?:file )?(.+)$').firstMatch(q);
    if(read!=null)return device('read_text_file',{'query':read[1]!});
    final message=RegExp(r'^(?:send|write|compose|draft) (?:a )?whatsapp(?: message)?(?: saying|:)? (.+)$',caseSensitive:false).firstMatch(raw);
    if(message!=null)return device('whatsapp_compose',{'body':message[1]!});
    final app=RegExp(r'^(?:open|launch|start) (?:the )?([a-z0-9 .-]{1,80})$').firstMatch(q);
    if(app!=null)return await phone.invokeMethod<String>('openApp',{'name':app[1]!})??'No app result.';
    return 'Unsupported local command. Try turn on the torch, set an alarm for 7 am, open Chrome, search for weather, or find my files.';
  }
  static Future<void> show(BuildContext context) async {
    final input=TextEditingController();
    String output='Speak or type a command. Supported spoken commands run directly; messages remain drafts for review.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState)=>AlertDialog(
      title:const Text('Phone control'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(output), const SizedBox(height:12),
        TextField(controller:input,decoration:const InputDecoration(hintText:'Turn on the torch')),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.mic),label:const Text('Speak command'),onPressed:() async {
          try{
            final spoken=await phone.invokeMethod<String>('localVoiceInput');
            if(ctx.mounted && spoken!=null && spoken.isNotEmpty){input.text=spoken;setState(()=>output='Running spoken command…');final result=await run(spoken);if(ctx.mounted)setState(()=>output=result);}
          }catch(e){if(ctx.mounted)setState(()=>output='Speech unavailable: $e');}
        }),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
        FilledButton(onPressed:() async {
          try{final result=await run(input.text);if(ctx.mounted)setState(()=>output=result);}
          catch(e){if(ctx.mounted)setState(()=>output='Android could not complete the command: $e');}
        },child:const Text('Run'))],
    )));
    input.dispose();
  }
  static Future<void> permissions(BuildContext context) async {
    String message='Allow only the permissions you want. Android asks for each special permission separately.';
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setState){
      Future<void> action(String method,{bool native=false}) async {
        try{final r=await (native?assistant:phone).invokeMethod<dynamic>(method);if(ctx.mounted)setState(()=>message=r?.toString()??'Return to BACY after approving.');}
        catch(e){if(ctx.mounted)setState(()=>message='Could not open setting: $e');}
      }
      return AlertDialog(title:const Text('Set up phone access'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(message),
          TextButton(onPressed:()=>action('runtimePermissions'),child:const Text('Microphone, camera, notifications')),
          TextButton(onPressed:()=>action('workspaceAllFiles'),child:const Text('Allow all shared files')),
          TextButton(onPressed:()=>action('overlayPermission'),child:const Text('Display over other apps')),
          TextButton(onPressed:()=>action('navigationPermission'),child:const Text('Accessibility (scroll and select)')),
          TextButton(onPressed:()=>action('requestWakePermissions',native:true),child:const Text('Hands-free background wake')),
          TextButton(onPressed:()=>action('batterySettings',native:true),child:const Text('Background battery settings')),
          TextButton(onPressed:()=>action('assistantRole',native:true),child:const Text('Default assistant')),
          TextButton(onPressed:()=>action('messageAccessSettings'),child:const Text('Message notification access')),
          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Done'))]);
    }));
  }
}
