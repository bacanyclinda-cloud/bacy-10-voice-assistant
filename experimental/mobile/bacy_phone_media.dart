import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class BacyPhoneMedia extends StatefulWidget{
  const BacyPhoneMedia({super.key});
  @override State<BacyPhoneMedia> createState()=>_BacyPhoneMediaState();
}
class _BacyPhoneMediaState extends State<BacyPhoneMedia>{
  PlatformFile? selected;
  VideoPlayerController? player;
  bool busy=false;
  String status='';
  bool get video=>['mp4','m4v','webm','mov'].contains(selected?.extension?.toLowerCase());
  bool get image=>['jpg','jpeg','png','webp','gif'].contains(selected?.extension?.toLowerCase());
  Future<void> pick()async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final result=await FilePicker.platform.pickFiles(type:FileType.any,withData:false);
      if(result==null||!mounted)return;
      final file=result.files.single;
      if(file.path==null)throw StateError('File is not available.');
      await player?.dispose();player=null;
      if(!mounted)return;
      setState((){selected=file;status='';});
      if(video){
        final controller=VideoPlayerController.file(File(file.path!));
        player=controller;
        await controller.initialize();
      }
    }catch(_){if(mounted)setState(()=>status='Could not preview this file.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){player?.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Phone files')),body:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('Choose a photo, video or document from your phone or a supported cloud storage app. Only selected files are opened.'),
    const SizedBox(height:16),FilledButton.icon(onPressed:busy?null:pick,icon:const Icon(Icons.folder_open),label:const Text('Choose a file')),
    if(busy)const LinearProgressIndicator(),
    if(selected!=null)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(selected!.name+' · '+(selected!.size/1024).toStringAsFixed(0)+' KB')),
    if(image&&selected?.path!=null)Image.file(File(selected!.path!),cacheWidth:1200,errorBuilder:(_,__,___)=>const Text('Image could not be opened.')),
    if(video&&player?.value.isInitialized==true)...[
      AspectRatio(aspectRatio:player!.value.aspectRatio,child:VideoPlayer(player!)),
      OutlinedButton(onPressed:()async{if(player!.value.isPlaying){await player!.pause();}else{await player!.play();}if(mounted)setState((){});},child:Text(player!.value.isPlaying?'Pause':'Play')),
    ],
    if(status.isNotEmpty)Text(status),
  ]));
}
