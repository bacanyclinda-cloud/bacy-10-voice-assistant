import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/app_ctrl.dart';
import 'bacy_nuance_bridge.dart';
import 'bacy_phone_command.dart';
import '../screens/bacy10_memory_screen.dart';

class BacyEngineShell extends StatefulWidget {
  const BacyEngineShell({super.key, required this.child});
  final Widget child;
  @override
  State<BacyEngineShell> createState()=>_BacyEngineShellState();
}
class _BacyEngineShellState extends State<BacyEngineShell> {
  bool nuance=false, switching=false, memoryOpen=false;
  late final Future<bool> Function() openMemory = _openMemory;
  Future<bool> _openMemory() async {
    if(!mounted||memoryOpen)return false;
    memoryOpen=true;
    try {
      Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const BacyMemoryScreen())).whenComplete(()=>memoryOpen=false);
      return true;
    }catch(_){memoryOpen=false;return false;}
  }
  @override
  void dispose(){
    if(identical(bacyOpenMemoryPanel,openMemory))bacyOpenMemoryPanel=null;
    if(identical(BacyPhoneCommand.openMemoryPanel,openMemory))BacyPhoneCommand.openMemoryPanel=null;
    super.dispose();
  }
  @override
  void initState(){
    super.initState();
    bacyOpenMemoryPanel=openMemory;
    BacyPhoneCommand.openMemoryPanel=openMemory;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if(!mounted || defaultTargetPlatform!=TargetPlatform.android)return;
      try{
        final first=await BacyPhoneCommand.phone.invokeMethod<bool>('firstPermissionSetup')??false;
        if(first&&mounted)await BacyPhoneCommand.permissions(context);
      }catch(_){}
    });
  }
  Future<void> select(bool value) async {
    if(switching||value==nuance)return;
    setState(()=>switching=true);
    try{
      if(value){
        BacyNuanceBridge.install();
        await context.read<AppCtrl>().disconnect();
        await BacyPhoneCommand.assistant.invokeMethod<String>('pauseWake');
      }
      if(mounted)setState(()=>nuance=value);
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not switch agent: $e')));
    }finally{if(mounted)setState(()=>switching=false);}
  }
  @override
  Widget build(BuildContext context)=>Material(
    color:const Color(0xff0b1415),
    child:SafeArea(bottom:false,child:Column(children:[
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Row(children:[
        Expanded(child:ChoiceChip(label:const Text('BACY'),selected:!nuance,onSelected:switching?null:(_)=>select(false))),
        const SizedBox(width:8),
        Expanded(child:ChoiceChip(label:const Text('Nuance'),selected:nuance,onSelected:switching?null:(_)=>select(true))),
        IconButton(tooltip:'Memory',icon:const Icon(Icons.folder_open_outlined),onPressed:()=>_openMemory()),
        IconButton(tooltip:'Phone controls',icon:const Icon(Icons.settings_voice),onPressed:switching?null:()=>BacyPhoneCommand.show(context)),
        IconButton(tooltip:'Permissions',icon:const Icon(Icons.security),onPressed:()=>BacyPhoneCommand.permissions(context)),
      ])),
      if(switching)const LinearProgressIndicator(),
      Expanded(child:nuance
        ? (defaultTargetPlatform==TargetPlatform.android
          ? const AndroidView(viewType:'bacy10/embedded_nuance')
          : const Center(child:Text('Nuance video is available on Android.')))
        : widget.child),
    ])),
  );
}
