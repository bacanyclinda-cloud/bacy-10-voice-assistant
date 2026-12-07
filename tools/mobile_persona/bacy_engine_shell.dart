import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../controllers/app_ctrl.dart';
import 'bacy_phone_command.dart';
import '../screens/bacy10_memory_screen.dart';

class BacyEngineShell extends StatefulWidget {
  const BacyEngineShell({super.key, required this.child});
  final Widget child;
  @override
  State<BacyEngineShell> createState()=>_BacyEngineShellState();
}

class _BacyEngineShellState extends State<BacyEngineShell> with WidgetsBindingObserver {
  bool memoryOpen=false;
  bool? filesGranted;
  Future<void> refreshAccess() async {
    if(defaultTargetPlatform!=TargetPlatform.android)return;
    try{
      final value=await BacyPhoneCommand.phone.invokeMethod<bool>('workspaceAllFilesStatus');
      if(mounted)setState(()=>filesGranted=value);
    }catch(_){if(mounted)setState(()=>filesGranted=null);}
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed)refreshAccess();
  }
  late final Future<bool> Function() openMemory = _openMemory;

  Future<bool> _openMemory() async {
    if(!mounted||memoryOpen)return false;
    memoryOpen=true;
    try {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder:(_)=>const BacyMemoryScreen(),
      )).whenComplete(()=>memoryOpen=false);
      return true;
    }catch(_){memoryOpen=false;return false;}
  }

  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshAccess();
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

  @override
  void dispose(){
    if(identical(bacyOpenMemoryPanel,openMemory))bacyOpenMemoryPanel=null;
    if(identical(BacyPhoneCommand.openMemoryPanel,openMemory))BacyPhoneCommand.openMemoryPanel=null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget _action(IconData icon,String label,VoidCallback action) => Expanded(
    child: InkWell(
      onTap:action,
      child: Padding(
        padding:const EdgeInsets.symmetric(vertical:12),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Icon(icon,size:21,color:const Color(0xffd6dde5)),
          const SizedBox(height:5),
          Text(label,style:const TextStyle(fontSize:11,color:Color(0xffd6dde5),fontWeight:FontWeight.w500)),
        ]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context)=>Material(
    color:const Color(0xff111418),
    child:Column(children:[
      Expanded(child:widget.child),
      ValueListenableBuilder<String>(valueListenable:BacyPhoneCommand.lastAction,builder:(_,result,__) {
        if(result=='No phone command yet.')return const SizedBox.shrink();
        return Padding(padding:const EdgeInsets.fromLTRB(14,4,14,2),child:Row(children:[
          const Icon(Icons.receipt_long_outlined,size:14,color:Color(0xffb9c2cc)),
          const SizedBox(width:8),
          Expanded(child:Text(result,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:Color(0xffb9c2cc)))),
        ]));
      }),
      if(defaultTargetPlatform==TargetPlatform.android) InkWell(
        onTap:() async {await BacyPhoneCommand.permissions(context);await refreshAccess();},
        child:Padding(padding:const EdgeInsets.symmetric(vertical:5,horizontal:14),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
          Icon(filesGranted==true?Icons.check_circle_outline:Icons.info_outline,size:13,color:filesGranted==true?const Color(0xff9fc9ae):const Color(0xffd8b68a)),
          const SizedBox(width:6),
          Flexible(child:Text(filesGranted==true?'Shared files connected':filesGranted==false?'All-files access not enabled':'File access not checked',style:const TextStyle(fontSize:11,color:Color(0xffb9c2cc)))),
        ])),
      ),
      SafeArea(top:false,child:Container(
        decoration:const BoxDecoration(
          color:Color(0xff1b2026),
          border:Border(top:BorderSide(color:Color(0xff303740))),
        ),
        child:Row(children:[
          _action(Icons.touch_app_outlined,'Control',()=>BacyPhoneCommand.show(context)),
          _action(Icons.folder_open_outlined,'Memory',()=>_openMemory()),
          _action(Icons.tune_rounded,'Access',()=>BacyPhoneCommand.permissions(context)),
        ]),
      )),
    ]),
  );
}
