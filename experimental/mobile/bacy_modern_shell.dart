import 'bacy_plugin_oauth.dart';
import 'bacy_google_screen.dart';
import 'bacy_phone_media.dart';
import 'bacy_tasks.dart';
import 'bacy_creation_screen.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../support/bacy10_memory.dart';
import '../support/bacy10_provider_settings.dart';
import '../screens/bacy10_memory_screen.dart';
import '../screens/bacy10_provider_settings_screen.dart';
import '../screens/bacy10_owner_instructions_screen.dart';
import '../screens/bacy10_connections_catalog_screen.dart';
import 'chatgpt_plan_device.dart';
import 'bacy_design_system.dart';
import 'bacy_offline_screen.dart';
import '../controllers/app_ctrl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

const _instructions = 'You are BACY 10, a personal assistant. Be natural, concise and truthful. Apply the owner’s saved communication preferences where relevant. Never claim an action succeeded unless confirmed.';
const _native = MethodChannel('bacy10/assistant');

void bacyOpen(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}
Widget legacyPage(Widget page) => page;
Widget chatPage({bool newConversation = false, bool search = false, bool attach = false, String draft = '', bool embedded = false, bool active = true}) =>
  ChatGptPlanDevice().screen(instructions: _instructions,
    newConversation: newConversation, search: search, attach: attach, draft: draft, embedded:embedded, active:active);

class BacyModernShell extends StatefulWidget {
  const BacyModernShell({super.key, required this.child});
  final Widget child;
  @override
  State<BacyModernShell> createState() => _BacyModernShellState();
}

class _BacyModernShellState extends State<BacyModernShell> {
  static const _brains=['ChatGPT','Gemini','Qwen','Gemma'];
  int _selected=0;
  int _offlineBrain=2;
  bool _offlineOpened=false;
  late final ChatGptPlanDevice _device=ChatGptPlanDevice();

  void _select(int next){
    if(next==_selected)return;
    FocusManager.instance.primaryFocus?.unfocus();
    if(_selected==1)context.read<AppCtrl?>()?.disconnect();
    setState((){
      _selected=next;
      if(next>=2){_offlineOpened=true;_offlineBrain=next;}
    });
  }

  Future<void> _shortcuts() async {
    final next=await showModalBottomSheet<String>(
      context:context,useSafeArea:true,builder:(sheet)=>SafeArea(child:SingleChildScrollView(
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          for(final row in [
            ('apps',Icons.link_rounded,'Connected apps'),
            ('mcp',Icons.extension_outlined,'MCP plugins'),
            ('wifi',Icons.wifi_rounded,'Wi-Fi'),
            ('files',Icons.folder_open_outlined,'Your files'),
            ('create',Icons.edit_note_rounded,'Create'),
            ('memory',Icons.hub_outlined,'Memory'),
            ('tasks',Icons.checklist_rounded,'Tasks'),
            ('routines',Icons.repeat_rounded,'Routines'),
            ('due',Icons.schedule_rounded,'Due soon'),
            ('settings',Icons.tune_rounded,'Settings'),
          ]) ListTile(leading:Icon(row.$2),title:Text(row.$3),onTap:()=>Navigator.pop(sheet,row.$1)),
        ]),
      )),
    );
    if(!mounted||next==null)return;
    if(next=='wifi'){
      try{await const MethodChannel('bacy10/internet').invokeMethod<void>('openInternetSettings');}
      catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('Open Wi-Fi from Android Settings.')));}
      return;
    }
    final page=switch(next){
      'apps'=>const BacyAppDirectory(),
      'mcp'=>const BacyPluginSettings(),
      'files'=>const BacyPhoneMedia(),
      'create'=>const BacyCreationScreen(),
      'memory'=>const BacyMemoryScreen(),
      'tasks'=>const BacyTasksScreen(),
      'routines'=>const BacyTasksScreen(routines:true),
      'due'=>const BacyTasksScreen(activity:true),
      _=>const BacyModernSettings(),
    };
    bacyOpen(context,page);
  }

  @override
  Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    return Scaffold(resizeToAvoidBottomInset:false,body:SafeArea(bottom:false,child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(20,8,8,4),child:Row(children:[
        Text('BACY 10',style:Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight:FontWeight.w700,letterSpacing:2.1)),
        const Spacer(),
        IconButton(tooltip:'Tools and settings',onPressed:_shortcuts,icon:const Icon(Icons.tune_rounded)),
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(12,2,12,5),
        child:DecoratedBox(decoration:BoxDecoration(
          color:c.surfaceContainer,borderRadius:BorderRadius.circular(16),
          border:Border.all(color:c.outlineVariant)),
          child:Row(children:List.generate(_brains.length,(index){
            final isSelected=index==_selected;
            return Expanded(child:Semantics(selected:isSelected,button:true,
              child:TextButton(onPressed:()=>_select(index),style:TextButton.styleFrom(
                padding:const EdgeInsets.symmetric(horizontal:2),
                minimumSize:const Size(0,48),
                shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),
                backgroundColor:isSelected?c.primaryContainer:Colors.transparent,
                foregroundColor:isSelected?c.onPrimaryContainer:c.onSurfaceVariant),
                child:Text(_brains[index],maxLines:1,overflow:TextOverflow.ellipsis))));
          })))),
      Expanded(child:IndexedStack(index:_selected<2?_selected:2,children:[
        TickerMode(enabled:_selected==0,child:_device.screen(instructions:_instructions,
          embedded:true,active:_selected==0)),
        TickerMode(enabled:_selected==1,child:widget.child),
        if(_offlineOpened)TickerMode(enabled:_selected>=2,child:BacyOfflineScreen(
          embedded:true,active:_selected>=2,preferredBrain:_offlineBrain==2?'qwen':'gemma'))
        else const SizedBox.shrink(),
      ])),
    ])));
  }
}

class BacyModernSettings extends StatelessWidget {
  const BacyModernSettings({super.key});
  @override
  Widget build(BuildContext context){
    final theme=Theme.of(context);
    return Scaffold(appBar:AppBar(title:const Text('Settings')),body:ListView(padding:const EdgeInsets.fromLTRB(20,12,20,24),children:[
      Text('Your BACY',style:theme.textTheme.headlineMedium),
      const SizedBox(height:20),
      _group(context,'Personal',[
        _row(context,Icons.person_outline_rounded,'About you','Your name and how I reply',const BacyPersonalisation()),
        _row(context,Icons.brightness_6_outlined,'Appearance','Colours and display',const BacyThemeSettings()),
        _row(context,Icons.multitrack_audio_rounded,'Voice','Choose a voice and connect',const BacyProviderSettingsScreen()),
      ]),
      _group(context,'Connections',[
        _row(context,Icons.link_rounded,'Apps','Manage connected accounts',const BacyAppDirectory()),
        _row(context,Icons.cloud_off_outlined,'Offline','Use the model included in BACY',const BacyOfflineScreen()),
        _row(context,Icons.account_circle_outlined,'Online account','Sign in or disconnect',chatPage()),
      ]),
      _group(context,'Privacy and device',[
        _row(context,Icons.shield_outlined,'Privacy','Memory and account access',const BacyPrivacySettings()),
        _row(context,Icons.mic_none_rounded,'Permissions','Microphone, alerts and hands-free',const BacyPermissionSettings()),
      ]),
    ]));
  }
  Widget _group(BuildContext context,String label,List<Widget> children)=>Padding(
    padding:const EdgeInsets.only(bottom:24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.only(left:4,bottom:8),child:Text(label,style:Theme.of(context).textTheme.labelLarge)),
      Material(color:Theme.of(context).colorScheme.surfaceContainer,borderRadius:BorderRadius.circular(22),
        clipBehavior:Clip.antiAlias,child:Column(children:[
          for(int i=0;i<children.length;i++)...[if(i>0)const Divider(height:1,indent:56,endIndent:16),children[i]],
        ])),
    ]));
  Widget _row(BuildContext context,IconData icon,String title,String subtitle,Widget page)=>ListTile(
    leading:Icon(icon),title:Text(title),subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right_rounded,size:18),
    onTap:()=>bacyOpen(context,page));
}

class BacyAppDirectory extends StatefulWidget {
  const BacyAppDirectory({super.key});
  @override
  State<BacyAppDirectory> createState()=>_BacyAppDirectoryState();
}
class _BacyAppDirectoryState extends State<BacyAppDirectory> {
  final _login=BacySupabaseLogin();
  bool _saved=false,_busy=false,_loading=true;
  @override
  void initState(){super.initState();_load();}
  Future<void> _load()async{
    final saved=await _login.hasGrant();
    if(mounted)setState((){_saved=saved;_loading=false;});
  }
  void _notice(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> _connect()async{
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Connect Supabase'),
      content:const Text('Supabase will open in your browser. Review the requested account permissions before authorizing. BACY currently targets read-only documentation; automatic tool execution is not enabled yet.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Continue'))]));
    if(accepted!=true||!mounted)return;
    setState(()=>_busy=true);
    try{await _login.connect();await _load();_notice('Authorisation saved on this device. Tool access still needs verification.');}
    catch(_){_notice('Could not complete provider sign-in. No connection was confirmed.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _disconnect()async{
    setState(()=>_busy=true);
    try{await _login.disconnect();await _load();_notice('Local authorisation removed. Check Supabase account settings to revoke access if needed.');}
    catch(_){_notice('Could not remove local authorisation.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Connected applications')),
    body:ListView(padding:const EdgeInsets.all(18),children:[
      Text('Your apps',style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:8),const Text('Choose an app, sign in and approve its permissions. BACY saves supported authorisations securely.'),
      const SizedBox(height:12),
      if(_busy||_loading)const LinearProgressIndicator(),
      ListTile(leading:const Icon(Icons.forum_outlined),title:const Text('ChatGPT'),
        subtitle:const Text('Sign in and check access'),
        onTap:()=>bacyOpen(context,chatPage())),
      ListTile(leading:const Icon(Icons.extension_outlined),title:const Text('MCP plugins'),
        subtitle:const Text('Manage approved servers for the voice agent'),
        onTap:()=>bacyOpen(context,const BacyPluginSettings())),
      ListTile(leading:const Icon(Icons.hub_outlined),title:const Text('BACY build monitoring'),
        subtitle:const Text('Public project status · no account required'),
        trailing:TextButton(onPressed:()=>bacyOpen(context,const BacyPluginSettings()),child:const Text('Set up'))),
      ListTile(leading:const Icon(Icons.account_circle_outlined),title:const Text('Google'),
        subtitle:const Text('Gmail, Drive, Calendar, Contacts, Photos, YouTube'),
        trailing:TextButton(onPressed:()=>bacyOpen(context,const BacyGoogleScreen()),child:const Text('Connect'))),
      ListTile(leading:const Icon(Icons.photo_library_outlined),title:const Text('Phone files'),subtitle:const Text('Open photos, videos and documents'),onTap:()=>bacyOpen(context,const BacyPhoneMedia())),
      ListTile(leading:const Icon(Icons.chat_outlined),title:const Text('WhatsApp'),
        subtitle:const Text('Personal pairing with BACY is not supported'),
        trailing:TextButton(onPressed:()=>launchUrl(Uri.https('faq.whatsapp.com','/1324084875126592/'),
          mode:LaunchMode.externalApplication),child:const Text('Official guide'))),
      for(final app in BacyPluginProvider.catalog.where((a)=>!['Gmail','Google Drive','Google Calendar','Google Contacts'].contains(a.name)))
        ListTile(leading:CircleAvatar(child:Text(app.name.substring(0,1))),title:Text(app.name),
          subtitle:Text(app.description+(!app.loginSupported?' · Setup required':_saved?' · Authorisation saved':' · Browser sign-in')),
          trailing:app.loginSupported?TextButton(onPressed:_busy||_loading?null:(_saved?_disconnect:_connect),child:Text(_saved?'Disconnect':'Connect')):
          const Text('Not ready')),
      if(_saved)ListTile(leading:const Icon(Icons.verified_user_outlined),
        title:const Text('Verify Supabase tools'),subtitle:const Text('Check live availability of documentation search'),
        onTap:_busy?null:()async{
          setState(()=>_busy=true);
          try{
            final tools=await _login.verifyTools();
            _notice(tools.isEmpty?'Connected server did not expose the expected documentation tool.':'Provider verified: '+tools.join(', '));
          }catch(_){_notice('Tool access could not be verified. Reconnect if authorisation has expired.');}
          finally{if(mounted)setState(()=>_busy=false);}
        }),
      const SizedBox(height:20),
      ExpansionTile(title:const Text('Advanced connections'),children:[
        ListTile(title:const Text('Manage existing developer connections'),
          onTap:()=>bacyOpen(context,const BacyPluginSettings())),
      ]),
    ]));
}

class BacyPluginSettings extends StatefulWidget {
  const BacyPluginSettings({super.key});
  @override
  State<BacyPluginSettings> createState() => _BacyPluginSettingsState();
}
class _BacyPluginSettingsState extends State<BacyPluginSettings> {
  final _slots = <String>['','',''];
  final _verified=<int,int>{};
  bool _loading = true, _enabled = false, _busy = false;
  String _key(int slot) => slot == 0 ? 'mcp_url' : 'mcp_url_${slot+1}';
  String _tokenKey(int slot) => slot == 0 ? 'mcp_bearer' : 'mcp_bearer_${slot+1}';
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    try {
      final values=await Future.wait(List.generate(3,(i)=>BacyProviderSettings.read(_key(i))));
      final enabled=(await BacyProviderSettings.read('mcp_enabled'))=='yes';
      if(mounted)setState((){_slots.setAll(0,values);_enabled=enabled;});
    }catch(_){_notice('Could not read saved connections.');}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  void _notice(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
  Future<void> _edit(int slot) async {
    final url=TextEditingController(text:_slots[slot]);
    final token=TextEditingController();
    final form=GlobalKey<FormState>();
    bool clearToken=false;
    final result=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SafeArea(child:SingleChildScrollView(
        padding:EdgeInsets.fromLTRB(20,8,20,20+MediaQuery.viewInsetsOf(ctx).bottom),
        child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(_slots[slot].isEmpty?'Add plugin':'Edit plugin',style:Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height:10),const Text('Use an HTTPS MCP endpoint you own or trust. Complete the service’s required authorisation separately.'),
          const SizedBox(height:16),
          TextFormField(controller:url,keyboardType:TextInputType.url,autocorrect:false,
            decoration:const InputDecoration(labelText:'HTTPS MCP endpoint'),
            validator:(value)=>BacyProviderSettings.validHttps(value?.trim()??'')?null:'Enter a valid authorised HTTPS endpoint.'),
          const SizedBox(height:12),
          TextField(controller:token,obscureText:true,enableSuggestions:false,autocorrect:false,
            decoration:const InputDecoration(labelText:'Bearer token (optional)',helperText:'Leave blank to preserve an existing token.')),
          if(_slots[slot].isNotEmpty)SwitchListTile.adaptive(value:clearToken,onChanged:(v)=>refresh(()=>clearToken=v),
            title:const Text('Remove the existing bearer token')),
          const SizedBox(height:16),
          FilledButton(onPressed:(){
            if(form.currentState?.validate()!=true)return;
            Navigator.pop(ctx,{'url':url.text.trim(),'token':token.text.trim(),'clear':clearToken});
          },child:const Text('Save plugin')),
        ]))))));
    url.dispose();token.dispose();
    if(result==null||!mounted)return;
    setState(()=>_busy=true);
    try{
      final endpoint=result['url'] as String;
      final bearer=result['token'] as String;
      // Never reuse a credential against a different host or endpoint.
      if(endpoint!=_slots[slot]||result['clear']==true)await BacyProviderSettings.save(_tokenKey(slot),'');
      if(bearer.isNotEmpty)await BacyProviderSettings.save(_tokenKey(slot),bearer);
      await BacyProviderSettings.save(_key(slot),endpoint);
      _verified.remove(slot);
      await _load();
      _notice('Saved configuration. Enable plugins and reconnect the existing voice agent to use it.');
    }catch(_){_notice('Plugin configuration could not be saved.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _remove(int slot) async {
    final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Remove this plugin?'),content:const Text('This deletes the local endpoint and bearer token, not the external account.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove'))]));
    if(approved!=true||!mounted)return;
    setState(()=>_busy=true);
    try{_verified.remove(slot);await BacyProviderSettings.save(_key(slot),'');await BacyProviderSettings.save(_tokenKey(slot),'');await _load();}
    catch(_){_notice('Could not remove the plugin.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _checkServer(int slot) async {
    if(_busy)return;
    setState(()=>_busy=true);
    try{
      final names=await BacyMcpProbe.tools(Uri.parse(_slots[slot]),
        await BacyProviderSettings.read(_tokenKey(slot)));
      if(mounted)setState(()=>_verified[slot]=names.length);
    }on StateError catch(e){if(mounted)setState(()=>_verified.remove(slot));_notice(e.message.toString());}
    catch(_){if(mounted)setState(()=>_verified.remove(slot));_notice('Server could not be reached.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  static const _sharedGateway = 'https://bacy10-shared-mcp.loopsecure-bacanyclinda.workers.dev/mcp';
  Future<void> _addSharedGateway() async {
    if (_busy || _loading) return;
    if (_slots.contains(_sharedGateway)) {
      _notice('BACY shared gateway is already configured.');
      return;
    }
    final slot = _slots.indexOf('');
    if (slot < 0) {
      _notice('All three plugin slots are occupied. Remove one first.');
      return;
    }
    setState(() => _busy = true);
    try {
      final names=await BacyMcpProbe.tools(Uri.parse(_sharedGateway));
      // No private credential is required for this public read-only endpoint.
      await BacyProviderSettings.save(_tokenKey(slot), '');
      await BacyProviderSettings.save(_key(slot), _sharedGateway);
      if(mounted)setState(()=>_verified[slot]=names.length);
      await _load();
      _notice('Public gateway verified. Enable plugins and reconnect voice to use it.');
    } catch (_) {
      _notice('Could not verify the public gateway. No connection was marked ready.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  Future<void> _toggle(bool enabled) async {
    setState(()=>_busy=true);
    try{await BacyProviderSettings.save('mcp_enabled',enabled?'yes':'no');
      if(mounted)setState(()=>_enabled=enabled);
      _notice('Reconnect the existing voice agent to apply.');
    }catch(_){_notice('Could not change the plugin setting.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar:AppBar(title:const Text('Connected applications')),
    body:ListView(padding:const EdgeInsets.all(18),children:[
      Text('Your plugins',style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:8),
      const Text('Manage real BACY MCP configurations. These are configured endpoints, not verified live connections. The original voice agent supports MCP; direct ChatGPT chat does not yet execute these tools.'),
      if(_loading||_busy)const LinearProgressIndicator(),
      SwitchListTile.adaptive(title:const Text('Enable configured plugins'),subtitle:const Text('Applies when the existing voice agent reconnects.'),
        value:_enabled,onChanged:_loading||_busy?null:_toggle),
      const SizedBox(height:8),
      for(int i=0;i<_slots.length;i++)if(_slots[i].isNotEmpty)
        ListTile(leading:const Icon(Icons.extension_outlined),title:Text(Uri.tryParse(_slots[i])?.host??'Configured MCP server'),
          subtitle:Text(_verified.containsKey(i)?'${_verified[i]} tools listed · not run':'Saved · not verified'),onTap:_busy?null:()=>_edit(i),
          trailing:PopupMenuButton<String>(tooltip:'Plugin options',
            onSelected:(v){if(v=='test'){_checkServer(i);}else{_remove(i);}},
            itemBuilder:(_)=>const [PopupMenuItem(value:'test',child:Text('Test connection')),
              PopupMenuItem(value:'remove',child:Text('Remove plugin'))])),
      if(!_loading&&_slots.every((slot)=>slot.isEmpty))const ListTile(title:Text('No MCP servers configured')),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:_loading||_busy||!_slots.contains('')?null:()=>_edit(_slots.indexOf('')),
        icon:const Icon(Icons.add_rounded),label:const Text('Add plugin')),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:_loading||_busy||!_slots.contains('')||_slots.contains(_sharedGateway)?null:_addSharedGateway,
        icon:const Icon(Icons.hub_outlined),label:const Text('Connect BACY public tools')),
      const Padding(padding:EdgeInsets.all(10),child:Text('Shared gateway currently reads public BACY build status only. Private account tools require separate authorisation.')),
      if(!_slots.contains(''))const Padding(padding:EdgeInsets.all(10),child:Text('All three existing MCP slots are occupied.')),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:()=>bacyOpen(context,legacyPage(const BacyConnectionsCatalogScreen())),
        icon:const Icon(Icons.extension_outlined),label:const Text('Browse supported setup guides')),
    ]));
}

class BacyPermissionSettings extends StatelessWidget {
  const BacyPermissionSettings({super.key});
  Future<void> _invoke(BuildContext context, String method) async {
    try { await _native.invokeMethod<dynamic>(method); }
    catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Android settings could not be opened.'))); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Device permissions')),
    body: ListView(children: [
      ListTile(leading: const Icon(Icons.mic_none), title: const Text('Microphone and notifications'), subtitle: const Text('Manage app permissions in Android'), onTap: () => _invoke(context,'appPermissions')),
      ListTile(leading: const Icon(Icons.battery_charging_full), title: const Text('Background operation'), onTap: () => _invoke(context,'batterySettings')),
      ListTile(leading: const Icon(Icons.record_voice_over_outlined), title: const Text('Hands-free wake permissions'), onTap: () => _invoke(context,'requestWakePermissions')),
      ListTile(leading: const Icon(Icons.voice_chat_outlined), title: const Text('Default Android assistant'), onTap: () => _invoke(context,'assistantRole')),
    ]));
}

class BacyPrivacySettings extends StatelessWidget {
  const BacyPrivacySettings({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Privacy and security')),
    body: ListView(children: [
      const ListTile(title: Text('Account credentials stay on your phone'), subtitle: Text('ChatGPT account tokens are not shared with MCP or cloud memory.')),
      ListTile(leading: const Icon(Icons.manage_accounts_outlined), title: const Text('Manage ChatGPT authorisation'), onTap: () => bacyOpen(context,chatPage())),
      ListTile(leading: const Icon(Icons.memory_outlined), title: const Text('Manage existing private memory'), onTap: () => bacyOpen(context,legacyPage(const BacyMemoryScreen()))),
      ListTile(leading: const Icon(Icons.security_outlined), title: const Text('Device permissions'), onTap: () => bacyOpen(context,const BacyPermissionSettings())),
    ]));
}

class BacyThemeSettings extends StatefulWidget {
  const BacyThemeSettings({super.key});
  @override
  State<BacyThemeSettings> createState() => _BacyThemeSettingsState();
}
class _BacyThemeSettingsState extends State<BacyThemeSettings> {
  late BacyTheme _mode = BacyAppearanceStore.state.value.mode;
  late Color _accent = BacyAppearanceStore.state.value.accent;
  late bool _modernPresence = BacyAppearanceStore.state.value.modernPresence;
  bool _saving = false;
  @override
  Widget build(BuildContext context) {
    final preview = BacyDesign.theme(_mode,_accent,MediaQuery.platformBrightnessOf(context));
    return Scaffold(appBar: AppBar(title: const Text('Appearance')), body: ListView(
      padding: const EdgeInsets.all(18), children: [
        Theme(data: preview, child: Builder(builder: (ctx) => AnimatedContainer(
          duration: BacyDesign.motion, padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: preview.scaffoldBackgroundColor,borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Good to see you.',style: preview.textTheme.headlineSmall?.copyWith(color: preview.colorScheme.onSurface)),
            const SizedBox(height: 16),
            const TextField(readOnly: true, decoration: InputDecoration(hintText: 'Ask anything')),
            const SizedBox(height: 12), FilledButton(onPressed: () => ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Theme preview only. Choose Apply theme to save.'))), child: const Text('Preview button')),
          ])))),
        const SizedBox(height: 16),
        Wrap(spacing: 8,runSpacing: 8,children: BacyTheme.values.map((mode) => ChoiceChip(
          label: Text(BacyDesign.labels[mode.index]),selected: _mode==mode,
          onSelected: (_) => setState(() => _mode=mode))).toList()),
        const SizedBox(height: 24),
        SwitchListTile.adaptive(value: _modernPresence,
          title: const Text('Audio line field'), subtitle: const Text('Switch off to restore the legacy voice visual'),
          onChanged: (value) => setState(() => _modernPresence = value)),
        const SizedBox(height: 12),
        const Text('Accent colour'),
        const SizedBox(height: 8),
        Wrap(spacing: 10,children: [const Color(0xFF676F60),const Color(0xFF6954A3),const Color(0xFF315C8A),
          const Color(0xFF9B543E),const Color(0xFF333333)].map((color) => IconButton(
          tooltip: 'Accent #${color.toARGB32().toRadixString(16).substring(2)}',
          onPressed: () => setState(() => _accent=color), icon: Icon(_accent==color ? Icons.check_circle : Icons.circle,color: color,size: 32))).toList()),
        TextButton(onPressed: () async {
          final input = TextEditingController();
          final raw = await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Custom accent'),
            content:TextField(controller:input,maxLength:7,decoration:const InputDecoration(hintText:'#667788')),
            actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
              FilledButton(onPressed:()=>Navigator.pop(ctx,input.text.trim()),child:const Text('Preview'))]));
          input.dispose();
          if (!mounted || raw==null) return;
          final hex=raw.replaceFirst('#','');
          if(RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) setState(()=>_accent=Color(0xFF000000|int.parse(hex,radix:16)));
          else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter six hexadecimal digits.')));
        }, child: const Text('Custom colour')),
        const SizedBox(height: 16),
        FilledButton(onPressed:_saving?null:() async {
          setState(()=>_saving=true);
          try { await BacyAppearanceStore.save(BacyAppearance(_mode,_accent, modernPresence: _modernPresence)); if(mounted) Navigator.pop(context); }
          catch (_) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Theme could not be saved.'))); }
          finally { if(mounted) setState(()=>_saving=false); }
        }, child:const Text('Apply theme')),
      ]));
  }
}

class BacyPersonalisation extends StatefulWidget {
  const BacyPersonalisation({super.key});
  @override
  State<BacyPersonalisation> createState()=>_BacyPersonalisationState();
}
class _BacyPersonalisationState extends State<BacyPersonalisation> {
  static const _storage = FlutterSecureStorage();
  final _values=<String,String>{'name':'Bacy','address':'Boss','style':'Naturally','personality':'Warm and direct','length':'Adaptive','preferences':''};
  bool _saving=false;
  bool _loading=true;
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    try {
      final raw=await _storage.read(key:'bacy_design_personalisation_v1');
      if(raw!=null && mounted) setState(()=>_values.addAll(Map<String,String>.from(jsonDecode(raw) as Map)));
    } finally {if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _edit(String key,String label) async {
    final editor=TextEditingController(text:_values[key]);
    final result=await showModalBottomSheet<String>(context:context,isScrollControlled:true,builder:(ctx)=>Padding(
      padding:EdgeInsets.fromLTRB(20,12,20,20+MediaQuery.viewInsetsOf(ctx).bottom),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(label,style:Theme.of(ctx).textTheme.titleLarge),
        const SizedBox(height:16),TextField(controller:editor,autofocus:true,maxLength:key=='preferences'?300:60,maxLines:key=='preferences'?3:1),
        FilledButton(onPressed:()=>Navigator.pop(ctx,editor.text.trim()),child:const Text('Save choice')),
      ])));
    editor.dispose();
    if(mounted && result!=null && (result.isNotEmpty || key=='preferences')) setState(()=>_values[key]=result);
  }
  Widget _choice(String key,String label)=>ListTile(title:Text(label),subtitle:Text(_values[key]!.isEmpty?'Not set':_values[key]!),trailing:const Icon(Icons.chevron_right_rounded,size:18),onTap:_saving?null:()=>_edit(key,label));
  Future<void> _save() async {
    setState(()=>_saving=true);
    try {
      final facts=await BacyMemory.readAll();
      final current=facts['owner_behavior_preferences']??'';
      const start='[BACY personalisation]';
      const end='[/BACY personalisation]';
      final previous=current.replaceAll(RegExp(r'\[BACY personalisation\][\s\S]*?\[/BACY personalisation\]'),'').trim();
      final next='$previous\n$start\nPreferred assistant name: ${_values['name']}. Address me as ${_values['address']}. Speaking style: ${_values['style']}. Personality: ${_values['personality']}. Response length: ${_values['length']}. Communication: ${_values['preferences']}\n$end'.trim();
      if(next.length>1200) throw StateError('Existing instructions and new preferences exceed the supported profile size.');
      final result=await BacyMemory.remember('owner_behavior_preferences',next);
      await _storage.write(key:'bacy_design_personalisation_v1',value:jsonEncode(_values));
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$result Reconnect voice to apply.')));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Preferences could not be saved. Check existing instructions and connection.')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  @override
  Widget build(BuildContext context){
    final theme=Theme.of(context),color=theme.colorScheme;
    return Scaffold(appBar:AppBar(title:const Text('About you')),body:ListView(padding:const EdgeInsets.fromLTRB(20,12,20,28),children:[
      if(_loading)const LinearProgressIndicator(),
      Text('Let’s make this personal.',style:theme.textTheme.headlineMedium),
      const SizedBox(height:8),
      Text('Choose how we talk to each other.',style:theme.textTheme.bodyLarge?.copyWith(color:color.onSurfaceVariant)),
      const SizedBox(height:24),
      Material(color:color.surfaceContainer,borderRadius:BorderRadius.circular(24),clipBehavior:Clip.antiAlias,
        child:Column(children:[
          _choice('address','What should I call you?'),
          const Divider(height:1,indent:16,endIndent:16),
          _choice('name','What should you call me?'),
          const Divider(height:1,indent:16,endIndent:16),
          _choice('style','How should I speak?'),
          const Divider(height:1,indent:16,endIndent:16),
          _choice('personality','My personality'),
          const Divider(height:1,indent:16,endIndent:16),
          _choice('length','Length of replies'),
          const Divider(height:1,indent:16,endIndent:16),
          _choice('preferences','Anything else I should know?'),
        ])),
      const SizedBox(height:24),
      Text('More options',style:theme.textTheme.labelLarge),
      ListTile(title:const Text('Appearance'),trailing:const Icon(Icons.chevron_right_rounded,size:18),onTap:()=>bacyOpen(context,const BacyThemeSettings())),
      ListTile(title:const Text('Voice'),trailing:const Icon(Icons.chevron_right_rounded,size:18),onTap:()=>bacyOpen(context,const BacyProviderSettingsScreen())),
      ListTile(title:const Text('Custom instructions'),trailing:const Icon(Icons.chevron_right_rounded,size:18),onTap:()=>bacyOpen(context,const BacyOwnerInstructionsScreen())),
      const SizedBox(height:12),
      FilledButton(onPressed:_loading||_saving?null:_save,child:Text(_saving?'Saving…':'Save')),
    ]));
  }
}
