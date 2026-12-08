import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'bacy_exports.dart';
import 'bacy_media_client.dart';
import '../screens/bacy10_provider_settings_screen.dart';

class BacyCreationScreen extends StatefulWidget {
  const BacyCreationScreen({super.key,this.initialText=''});
  final String initialText;
  @override
  State<BacyCreationScreen> createState()=>_BacyCreationScreenState();
}
class _BacyCreationScreenState extends State<BacyCreationScreen> {
  final _title=TextEditingController(text:'BACY creation');
  late final _body=TextEditingController(text:widget.initialText);
  final _media=BacyMediaClient();
  String _format='pdf',_status='';
  bool _busy=false,_portrait=false;
  BacyMedia? _result,_reference;
  @override
  void dispose(){_title.dispose();_body.dispose();super.dispose();}
  Future<void> _save(Uint8List bytes,String ext)async{
    final name=BacyExports.safeName(_title.text);
    final path=await FilePicker.platform.saveFile(dialogTitle:'Save BACY creation',
      fileName:(name.isEmpty?'bacy_creation':name)+'.'+ext,bytes:bytes);
    if(mounted)setState(()=>_status=path==null?'Save cancelled.':'File saved.');
  }
  Future<void> _chooseImage()async{
    try{
      final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg'],withData:false);
      if(picked==null||!mounted)return;
      final f=picked.files.single;
      if(f.path==null||f.size<1||f.size>4*1024*1024)throw StateError('Choose an image up to 4 MB.');
      final input=File(f.path!);
      final bytes=BytesBuilder(copy:false);
      await for(final chunk in input.openRead()){
        bytes.add(chunk);if(bytes.length>4*1024*1024)throw StateError('Image exceeds 4 MB.');
      }
      final mime=f.extension?.toLowerCase()=='png'?'image/png':'image/jpeg';
      if(mounted)setState(()=>_reference=BacyMedia(bytes.takeBytes(),mime));
    }catch(_){if(mounted)setState(()=>_status='Could not open the reference image.');}
  }
  Future<void> _create()async{
    if(_busy)return;
    final body=_body.text.trim(),title=_title.text.trim();
    if(body.isEmpty){setState(()=>_status='Enter content or a prompt first.');return;}
    if(body.length>60000){setState(()=>_status='Content exceeds 60,000 characters.');return;}
    final remote=_format=='image'||_format=='video';
    if(remote){
      if(!await _media.configured()){
        if(mounted)setState(()=>_status='Gemini is not configured. Open provider settings to use an existing authorised credential.');
        return;
      }
      if(!mounted)return;
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Generate with Gemini?'),
        content:const Text('Your prompt and selected reference image, if applicable, are sent to Google. Media generation may incur separate charges and require a paid plan. One request only; no automatic retries. Review your provider pricing before continuing.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Generate once'))]));
      if(confirmed!=true||!mounted)return;
    }
    setState((){_busy=true;_status=remote?'Requesting media…':'Creating local document…';_result=null;});
    try{
      if(remote){
        final result=_format=='image'?await _media.image(body,reference:_reference):await _media.video(body,portrait:_portrait);
        if(mounted)setState((){_result=result;_status='Media returned by provider. Save the file to keep it.';});
      }else{
        final bytes=switch(_format){
          'pdf'=>await BacyExports.pdf(title,body),
          'docx'=>BacyExports.docx(title,body),
          'xlsx'=>BacyExports.xlsx(body),
          _=>throw StateError('Unsupported format')
        };
        if(mounted)await _save(bytes,_format);
      }
    }catch(e){
      if(mounted)setState(()=>_status=e is StateError?e.message.toString():'Creation failed. Check provider access, format or storage.');
    }finally{if(mounted)setState(()=>_busy=false);}
  }
  @override
  Widget build(BuildContext context){
    final remote=_format=='image'||_format=='video';
    return Scaffold(appBar:AppBar(title:const Text('Creation studio')),
      body:ListView(padding:const EdgeInsets.all(18),children:[
        Text('Create with BACY',style:Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height:8),
        const Text('Documents are generated privately on your phone. AI images and videos require a supported provider and separate usage allowance.'),
        const SizedBox(height:16),
        Wrap(spacing:8,runSpacing:8,children:[
          for(final entry in const {'pdf':'PDF','docx':'Word','xlsx':'Excel','image':'Image / edit','video':'Video'}.entries)
            ChoiceChip(label:Text(entry.value),selected:_format==entry.key,onSelected:_busy?null:(_)=>setState((){
              _format=entry.key;_result=null;_status='';
            })),
        ]),
        const SizedBox(height:16),
        TextField(controller:_title,enabled:!_busy,maxLength:100,decoration:const InputDecoration(labelText:'File title')),
        TextField(controller:_body,enabled:!_busy,minLines:5,maxLines:12,maxLength:remote?4000:60000,
          decoration:InputDecoration(labelText:remote?'Describe what to generate':_format=='xlsx'?'Tab-separated rows and columns':'Document content')),
        if(_format=='xlsx')const Text('Use tabs between cells and new lines between rows. Up to 1,000 rows and 50 columns; values are stored as text.'),
        if(_format=='pdf')const Text('PDF export uses built-in Latin fonts; other scripts may require a different document format.'),
        if(_format=='image')...[
          OutlinedButton.icon(onPressed:_busy?null:_chooseImage,icon:const Icon(Icons.add_photo_alternate_outlined),label:const Text('Optional reference image')),
          if(_reference!=null)Row(children:[
            SizedBox(width:76,height:76,child:Image.memory(_reference!.bytes,fit:BoxFit.cover)),
            const Expanded(child:Text('Reference selected')),
            IconButton(onPressed:_busy?null:()=>setState(()=>_reference=null),icon:const Icon(Icons.close)),
          ]),
        ],
        if(_format=='video')SwitchListTile.adaptive(title:const Text('Portrait video'),subtitle:const Text('6 seconds · 360p · provider availability varies'),
          value:_portrait,onChanged:_busy?null:(v)=>setState(()=>_portrait=v)),
        if(remote)TextButton(onPressed:_busy?null:()=>Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>const BacyProviderSettingsScreen())),
          child:const Text('Manage Gemini provider')),
        const SizedBox(height:12),
        FilledButton.icon(onPressed:_busy?null:_create,icon:Icon(remote?Icons.auto_awesome_outlined:Icons.save_alt),label:Text(remote?'Generate':'Create and save')),
        if(_busy)const LinearProgressIndicator(),
        if(_status.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(_status)),
        if(_result!=null)...[
          if(_result!.mime.startsWith('image/'))Image.memory(_result!.bytes,fit:BoxFit.contain),
          if(_result!.mime=='video/mp4')const ListTile(leading:Icon(Icons.movie_outlined),title:Text('Video file ready'),subtitle:Text('Save to play in your video player.')),
          OutlinedButton.icon(onPressed:_busy?null:()async{
            try{await _save(_result!.bytes,_result!.extension);}
            catch(_){if(mounted)setState(()=>_status='Could not save the file.');}
          },icon:const Icon(Icons.download),label:const Text('Save generated media')),
        ],
      ]));
  }
}
