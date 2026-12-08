import 'bacy_plugin_oauth.dart';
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

const _instructions = 'You are BACY 10, a personal assistant. Be natural, concise and truthful. Apply the owner’s saved communication preferences where relevant. Never claim an action succeeded unless confirmed.';
const _native = MethodChannel('bacy10/assistant');

void bacyOpen(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}
Widget legacyPage(Widget page) => page;
Widget chatPage({bool newConversation = false, bool search = false, bool attach = false, String draft = ''}) =>
  ChatGptPlanDevice().screen(instructions: _instructions,
    newConversation: newConversation, search: search, attach: attach, draft: draft);

class BacyModernShell extends StatefulWidget {
  const BacyModernShell({super.key, required this.child});
  final Widget child;
  @override
  State<BacyModernShell> createState() => _BacyModernShellState();
}

class _BacyModernShellState extends State<BacyModernShell> {
  bool _open=false;
  int _tab=0;
  bool _offlineMode=false;
  String _filter='',_address='Boss';
  final _draft=TextEditingController();
  final _search=TextEditingController();
  @override
  void initState(){super.initState();_loadName();}
  Future<void> _loadName()async{
    try{
      final raw=await const FlutterSecureStorage().read(key:'bacy_design_personalisation_v1');
      final value=raw==null?null:(jsonDecode(raw) as Map)['address'];
      if(mounted&&value is String&&value.trim().isNotEmpty)setState(()=>_address=value.trim());
    }catch(_){/* retain default */}
  }
  @override
  void dispose(){_draft.dispose();_search.dispose();super.dispose();}
  void _toggle(){HapticFeedback.selectionClick();setState(()=>_open=!_open);}
  void _select(int index){HapticFeedback.selectionClick();setState((){_tab=index;_open=false;});}
  Future<void> _go(Widget page)async{
    setState(()=>_open=false);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>page));
    if(mounted)await _loadName();
  }
  void _send(){
    final value=_draft.text.trim();
    if(value.isEmpty)return;
    _go(_offlineMode?BacyOfflineScreen(draft:value):chatPage(draft:value));
  }
  Widget _control(IconData icon,String label,VoidCallback action){
    final c=Theme.of(context).colorScheme;
    return Material(color:c.surfaceContainer,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(17)),
      child:IconButton(tooltip:label,onPressed:action,icon:Icon(icon),constraints:const BoxConstraints(minHeight:48,minWidth:48)));
  }
  Widget _home(){
    final theme=Theme.of(context),c=theme.colorScheme;
    return LayoutBuilder(builder:(context,limits)=>Column(children:[
      Expanded(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.symmetric(horizontal:28,vertical:18),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          const SizedBox(height:12),
          Text('Hello, $_address.',textAlign:TextAlign.center,style:theme.textTheme.headlineMedium?.copyWith(
            fontWeight:FontWeight.w500,letterSpacing:-1.2)),
          const SizedBox(height:8),
          Text('What would you like to work on?',textAlign:TextAlign.center,
            style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w400,color:c.onSurfaceVariant)),
          const SizedBox(height:24),
          SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Online'),icon:Icon(Icons.cloud_outlined)),ButtonSegment(value:true,label:Text('Offline'),icon:Icon(Icons.phonelink_lock_outlined))],selected:{_offlineMode},onSelectionChanged:(value)=>setState(()=>_offlineMode=value.first),showSelectedIcon:false),
          const SizedBox(height:12),
          Wrap(alignment:WrapAlignment.center,spacing:8,runSpacing:8,children:[
            ActionChip(avatar:const Icon(Icons.edit_note_outlined,size:18),label:const Text('Write something'),onPressed:()=>_go(_offlineMode?const BacyOfflineScreen(draft:'Help me write '):chatPage(draft:'Help me write '))),
            ActionChip(avatar:const Icon(Icons.cloud_off_outlined,size:18),label:const Text('Create a file'),onPressed:()=>_go(const BacyCreationScreen())),
          ]),
        ])))),
      Padding(padding:const EdgeInsets.fromLTRB(16,4,16,12),child:Material(color:c.surfaceContainer,
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(26),side:BorderSide(color:c.outlineVariant.withValues(alpha:.40))),
        child:Padding(padding:const EdgeInsets.symmetric(horizontal:5,vertical:4),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
          IconButton(tooltip:'Add files and tools',onPressed:()=>_go(chatPage(attach:true)),icon:const Icon(Icons.add_rounded)),
          Expanded(child:TextField(controller:_draft,minLines:1,maxLines:4,onChanged:(_)=>setState((){}),
            textInputAction:TextInputAction.send,onSubmitted:(_)=>_send(),
            decoration:const InputDecoration(hintText:'Ask anything',filled:false,border:InputBorder.none,
              enabledBorder:InputBorder.none,focusedBorder:InputBorder.none,contentPadding:EdgeInsets.symmetric(vertical:12)))),
          if(_draft.text.trim().isEmpty)IconButton(tooltip:'Open live voice',onPressed:()=>_select(1),icon:const Icon(Icons.mic_none_rounded))
          else IconButton.filled(tooltip:'Continue to conversation',onPressed:_send,icon:const Icon(Icons.arrow_upward_rounded)),
        ])))),
    ]));
  }
  List<({String title,String note,IconData icon,Widget page})> get _tools=>[
    (title:'Offline AI',note:'On-device intelligence',icon:Icons.cloud_off_outlined,page:const BacyOfflineScreen()),
    (title:'Creation',note:'Images, video, documents',icon:Icons.auto_awesome_outlined,page:const BacyCreationScreen()),
    (title:'Files',note:'Upload and analyse',icon:Icons.folder_open_outlined,page:chatPage(attach:true)),
    (title:'Connections',note:'Apps and plugins',icon:Icons.extension_outlined,page:const BacyAppDirectory()),
    (title:'Memory',note:'Private memory workspace',icon:Icons.hub_outlined,page:legacyPage(const BacyMemoryScreen())),
    (title:'Tasks',note:'Your to-do list',icon:Icons.checklist_rounded,page:const BacyTasksScreen()),
    (title:'Routines',note:'Repeating activities',icon:Icons.repeat_rounded,page:const BacyTasksScreen(routines:true)),
    (title:'Activity',note:'Due tasks',icon:Icons.notifications_none_rounded,page:const BacyTasksScreen(activity:true)),
    (title:'History',note:'Saved conversations',icon:Icons.history_rounded,page:chatPage(search:true)),
    (title:'Personalise',note:'Make BACY yours',icon:Icons.tune_rounded,page:const BacyPersonalisation()),
    (title:'Settings',note:'Voice, account, appearance',icon:Icons.settings_outlined,page:const BacyModernSettings()),
  ];
  Widget _library(){
    final theme=Theme.of(context),c=theme.colorScheme;
    final tools=_tools.where((t)=>(t.title+' '+t.note).toLowerCase().contains(_filter)).toList();
    return LayoutBuilder(builder:(context,size)=>Column(children:[
      Expanded(child:CustomScrollView(slivers:[
        SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,14,20,18),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Your workspace',style:theme.textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w500,letterSpacing:-.8)),
            const SizedBox(height:4),
            Text('Everything you can do with BACY.',style:TextStyle(color:c.onSurfaceVariant)),
          ]))),
        if(tools.isEmpty)const SliverToBoxAdapter(child:Padding(padding:EdgeInsets.all(24),child:Text('No matching tools.'))),
        SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,18),sliver:SliverGrid(
          gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:size.maxWidth>700?4:2,
            mainAxisSpacing:12,crossAxisSpacing:12,mainAxisExtent:166),
          delegate:SliverChildBuilderDelegate((context,index){
            final t=tools[index];
            return Material(color:c.surfaceContainer,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(23),
              side:BorderSide(color:c.outlineVariant.withValues(alpha:.30))),clipBehavior:Clip.antiAlias,
              child:InkWell(onTap:()=>_go(t.page),child:Padding(padding:const EdgeInsets.all(15),child:Column(
                crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(t.title,style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w600),maxLines:1,overflow:TextOverflow.ellipsis),
                  const SizedBox(height:4),Text(t.note,style:theme.textTheme.bodySmall?.copyWith(color:c.onSurfaceVariant),maxLines:2,overflow:TextOverflow.ellipsis),
                  const Spacer(),Icon(t.icon,color:c.primary,size:25),
                ]))));
          },childCount:tools.length))),
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(16,0,16,10),child:TextField(controller:_search,
        onChanged:(v)=>setState(()=>_filter=v.trim().toLowerCase()),
        decoration:InputDecoration(prefixIcon:const Icon(Icons.search_rounded),hintText:'Find a tool',
          suffixIcon:_filter.isEmpty?null:IconButton(tooltip:'Clear search',onPressed:()=>setState((){_search.clear();_filter='';}),icon:const Icon(Icons.close))))),
    ]));
  }
  Widget _nav(){
    final c=Theme.of(context).colorScheme;
    return Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
      for(final item in [(0,Icons.home_outlined,'Home'),(1,Icons.graphic_eq_rounded,'Voice'),(2,Icons.grid_view_rounded,'Workspace')])
        Semantics(selected:_tab==item.$1,button:true,child:Tooltip(message:item.$3,child:InkWell(
          borderRadius:BorderRadius.circular(22),onTap:()=>_select(item.$1),
          child:AnimatedContainer(duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180),
            width:86,height:64,decoration:BoxDecoration(color:_tab==item.$1?c.surfaceContainerHighest:Colors.transparent,borderRadius:BorderRadius.circular(22)),
            child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              Icon(item.$2,size:23,color:_tab==item.$1?c.onSurface:c.onSurfaceVariant),
              Text(item.$3,style:Theme.of(context).textTheme.labelSmall?.copyWith(color:c.onSurfaceVariant)),
            ]))))),
    ]);
  }
  Widget _item(IconData icon,String title,VoidCallback action)=>ListTile(leading:Icon(icon),title:Text(title),onTap:action,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)));
  @override
  Widget build(BuildContext context){
    final theme=Theme.of(context),c=theme.colorScheme;
    final width=MediaQuery.sizeOf(context).width;
    final panel=(width*.88).clamp(230.0,360.0).toDouble();
    final motion=MediaQuery.disableAnimationsOf(context)?Duration.zero:BacyDesign.motion;
    return PopScope(canPop:!_open&&_tab==0,onPopInvokedWithResult:(didPop,_){
      if(!didPop){if(_open){_toggle();}else{_select(0);}}
    },child:Scaffold(body:SafeArea(child:Stack(children:[
      Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(16,8,16,6),child:Row(children:[
          _control(Icons.menu_rounded,'Open navigation',_toggle),
          const Spacer(),const BacyWordmark(),
          const Spacer(),
          _control(_tab==2?Icons.settings_outlined:Icons.graphic_eq_rounded,
            _tab==2?'Settings':'Live voice',_tab==2?()=>_go(const BacyModernSettings()):()=>_select(1)),
        ])),
        Expanded(child:IndexedStack(index:_tab,sizing:StackFit.expand,children:[
          _home(),TickerMode(enabled:_tab==1,child:widget.child),_library(),
        ])),
        Padding(padding:const EdgeInsets.fromLTRB(10,4,10,6),child:_nav()),
      ]),
      if(_open)Positioned.fill(child:GestureDetector(onTap:_toggle,child:ColoredBox(color:Colors.black.withValues(alpha:.18)))),
      AnimatedPositioned(duration:motion,curve:BacyDesign.curve,left:_open?0:-panel-12,top:0,bottom:0,width:panel,
        child:IgnorePointer(ignoring:!_open,child:ExcludeSemantics(excluding:!_open,
          child:Material(color:c.surface,borderRadius:const BorderRadius.horizontal(right:Radius.circular(28)),clipBehavior:Clip.antiAlias,
            child:Column(children:[
              Padding(padding:const EdgeInsets.fromLTRB(16,10,8,12),child:Row(children:[
                const BacyWordmark(),const Spacer(),
                IconButton(tooltip:'Close navigation',onPressed:_toggle,icon:const Icon(Icons.close_rounded)),
              ])),
              Expanded(child:ListView(padding:const EdgeInsets.symmetric(horizontal:10),children:[
                _item(Icons.home_outlined,'Home',()=>_select(0)),
                _item(Icons.graphic_eq_rounded,'Live voice',()=>_select(1)),
                _item(Icons.grid_view_rounded,'Workspace',()=>_select(2)),
                const Divider(),
                Padding(padding:const EdgeInsets.fromLTRB(16,12,16,4),child:Text('Conversations',style:theme.textTheme.labelLarge)),
                _item(Icons.add_comment_outlined,'New conversation',()=>_go(chatPage(newConversation:true))),
                _item(Icons.history_rounded,'Search conversations',()=>_go(chatPage(search:true))),
                _item(Icons.cloud_off_outlined,'Offline conversation',()=>_go(const BacyOfflineScreen())),
                Padding(padding:const EdgeInsets.fromLTRB(16,12,16,4),child:Text('Tools',style:theme.textTheme.labelLarge)),
                _item(Icons.extension_outlined,'Connected applications',()=>_go(const BacyAppDirectory())),
                _item(Icons.folder_open_outlined,'Files and documents',()=>_go(chatPage(attach:true))),
                _item(Icons.hub_outlined,'Memory workspace',()=>_go(legacyPage(const BacyMemoryScreen()))),
                _item(Icons.auto_awesome_outlined,'Creation studio',()=>_go(const BacyCreationScreen())),
                _item(Icons.checklist_rounded,'Tasks',()=>_go(const BacyTasksScreen())),
                _item(Icons.repeat_rounded,'Routines',()=>_go(const BacyTasksScreen(routines:true))),
                _item(Icons.notifications_none_rounded,'Due activity',()=>_go(const BacyTasksScreen(activity:true))),
              ])),
              Padding(padding:const EdgeInsets.all(12),child:Row(children:[
                Expanded(child:FilledButton.icon(onPressed:()=>_go(chatPage(newConversation:true)),icon:const Icon(Icons.edit_outlined),label:const Text('New'))),
                const SizedBox(width:8),
                IconButton(tooltip:'Search history',onPressed:()=>_go(chatPage(search:true)),icon:const Icon(Icons.search_rounded)),
                IconButton(tooltip:'Settings',onPressed:()=>_go(const BacyModernSettings()),icon:const Icon(Icons.settings_outlined)),
              ])),
              ListTile(leading:const Icon(Icons.person_outline),title:const Text('Your profile'),onTap:()=>_go(const BacyPersonalisation())),
            ]))))),
    ]))));
  }
}

class BacyModernSettings extends StatelessWidget {
  const BacyModernSettings({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      _section(context, 'Make it yours', [
        _row(context, Icons.person_outline, 'Personalisation', 'Name, tone and communication preferences', const BacyPersonalisation()),
        _row(context, Icons.palette_outlined, 'Appearance', 'Theme and custom accent', const BacyThemeSettings()),
      ]),
      _section(context, 'Assistant', [
        _row(context, Icons.graphic_eq_rounded, 'Voice and audio', 'Existing voice choices and providers', legacyPage(const BacyProviderSettingsScreen())),
        _row(context, Icons.psychology_outlined, 'Memory and intelligence', 'Existing private memories', legacyPage(const BacyMemoryScreen())),
        _row(context, Icons.cloud_off_outlined, 'Offline intelligence', 'Use the included private model', const BacyOfflineScreen()),
        _row(context, Icons.extension_outlined, 'Connected applications', 'Sign in and authorize apps', const BacyAppDirectory()),
      ]),
      _section(context, 'Device and account', [
        _row(context, Icons.notifications_none_rounded, 'Due activity', 'View due tasks and routines', const BacyTasksScreen(activity:true)),
        _row(context, Icons.checklist_rounded, 'Tasks', 'Manage private local tasks', const BacyTasksScreen()),
        _row(context, Icons.repeat_rounded, 'Routines', 'Daily and weekly routines', const BacyTasksScreen(routines:true)),
        _row(context, Icons.notifications_active_outlined, 'Notification permissions', 'Android notification settings', const BacyPermissionSettings()),
        _row(context, Icons.security_outlined, 'Device permissions', 'Microphone and hands-free controls', const BacyPermissionSettings()),
        _row(context, Icons.lock_outline, 'Privacy and security', 'Manage memory or account authorisation', const BacyPrivacySettings()),
        _row(context, Icons.account_circle_outlined, 'Account', 'ChatGPT sign-in and disconnect', chatPage()),
      ]),
    ]));
  Widget _section(BuildContext context, String name, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16,8,16,8), child: Text(name, style: Theme.of(context).textTheme.titleSmall)),
      ...children,
    ]));
  Widget _row(BuildContext context, IconData icon, String title, String subtitle, Widget page) => ListTile(
    leading: Icon(icon), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () => bacyOpen(context,page));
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
      ListTile(leading:const Icon(Icons.hub_outlined),title:const Text('BACY build monitoring'),
        subtitle:const Text('Public project status · no account required'),
        trailing:TextButton(onPressed:()=>bacyOpen(context,const BacyPluginSettings()),child:const Text('Set up'))),
      for(final app in BacyPluginProvider.catalog)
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
    try{await BacyProviderSettings.save(_key(slot),'');await BacyProviderSettings.save(_tokenKey(slot),'');await _load();}
    catch(_){_notice('Could not remove the plugin.');}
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
      // No private credential is required for this public read-only endpoint.
      await BacyProviderSettings.save(_tokenKey(slot), '');
      await BacyProviderSettings.save(_key(slot), _sharedGateway);
      await _load();
      _notice('Shared gateway saved. Enable plugins and reconnect voice to use it.');
    } catch (_) {
      _notice('Could not save the shared gateway.');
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
          subtitle:const Text('Configured · connection not verified'),onTap:_busy?null:()=>_edit(i),
          trailing:IconButton(tooltip:'Remove plugin',onPressed:_busy?null:()=>_remove(i),icon:const Icon(Icons.close_rounded))),
      if(!_loading&&_slots.every((slot)=>slot.isEmpty))const ListTile(title:Text('No MCP servers configured')),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:_loading||_busy||!_slots.contains('')?null:()=>_edit(_slots.indexOf('')),
        icon:const Icon(Icons.add_rounded),label:const Text('Add plugin')),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:_loading||_busy||!_slots.contains('')||_slots.contains(_sharedGateway)?null:_addSharedGateway,
        icon:const Icon(Icons.hub_outlined),label:const Text('Add BACY shared gateway')),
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
  Widget _word(String key,String label)=>ActionChip(label:Text(_values[key]!),onPressed:()=>_edit(key,label));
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
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Personalisation')),body:ListView(padding:const EdgeInsets.all(22),children:[
    if(_loading)const LinearProgressIndicator(),
    Text('Make it yours.',style:Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height:22),
    Wrap(crossAxisAlignment:WrapCrossAlignment.center,spacing:6,runSpacing:8,children:[
      const Text('Hey,'),_word('address','Preferred form of address'),const Text('my name is'),_word('name','Assistant name'),
      const Text('and I speak'),_word('style','Speaking style'),const Text('to you.'),
    ]),
    const SizedBox(height:24),
    ListTile(title:const Text('Personality'),subtitle:Text(_values['personality']!),onTap:()=>_edit('personality','Personality')),
    ListTile(title:const Text('Response length'),subtitle:Text(_values['length']!),onTap:()=>_edit('length','Response length')),
    ListTile(title:const Text('Communication preferences'),subtitle:Text(_values['preferences']!.isEmpty?'Add preferences':_values['preferences']!),onTap:()=>_edit('preferences','Communication preferences')),
    ListTile(title:const Text('Appearance and accent'),trailing:const Icon(Icons.chevron_right_rounded),onTap:()=>bacyOpen(context,const BacyThemeSettings())),
    ListTile(title:const Text('Voice'),subtitle:const Text('Configure existing voice profiles'),trailing:const Icon(Icons.chevron_right_rounded),onTap:()=>bacyOpen(context,legacyPage(const BacyProviderSettingsScreen()))),
    ListTile(title:const Text('Advanced personal instructions'),onTap:()=>bacyOpen(context,legacyPage(const BacyOwnerInstructionsScreen()))),
    const SizedBox(height:20),FilledButton(onPressed:_loading||_saving?null:_save,child:const Text('Save personalisation')),
  ]));
}
