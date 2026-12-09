import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../support/bacy_exports.dart';

Future<void> showBacyOfficeExport(BuildContext context) async {
  await showDialog<void>(context:context,builder:(_)=>const _BacyOfficeExport());
}

class _BacyOfficeExport extends StatefulWidget{
  const _BacyOfficeExport();
  @override
  State<_BacyOfficeExport> createState()=>_BacyOfficeExportState();
}
class _BacyOfficeExportState extends State<_BacyOfficeExport>{
  final _title=TextEditingController();
  final _body=TextEditingController();
  bool _sheet=false, _saving=false;
  String? _status;
  @override
  void dispose(){_title.dispose();_body.dispose();super.dispose();}

  Future<void> _save()async{
    final content=_body.text.replaceAll('\r\n','\n').replaceAll('\r','\n');
    if(content.trim().isEmpty){setState(()=>_status='Add some text first.');return;}
    final title=_title.text.trim().isEmpty?'BACY document':_title.text.trim();
    final name=BacyExports.safeName(title);
    setState((){_saving=true;_status=null;});
    try{
      final bytes=_sheet?BacyExports.xlsx(content):BacyExports.docx(title,content);
      final path=await FilePicker.platform.saveFile(
        fileName:'${name.isEmpty?"BACY_document":name}.${_sheet?"xlsx":"docx"}',
        bytes:bytes,
      );
      if(mounted)setState(()=>_status=path==null?'No file saved.':'File saved.');
    }on FormatException catch(error){
      if(mounted)setState(()=>_status=error.message);
    }catch(_){
      if(mounted)setState(()=>_status='Could not save the file. Try another folder.');
    }finally{
      if(mounted)setState(()=>_saving=false);
    }
  }

  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:const Text('Export a document'),
    scrollable:true,
    content:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButton<bool>(isExpanded:true,value:_sheet,
        items:const [
          DropdownMenuItem(value:false,child:Text('Word document (.docx)')),
          DropdownMenuItem(value:true,child:Text('Excel spreadsheet (.xlsx)')),
        ],
        onChanged:_saving?null:(value){if(value!=null)setState((){_sheet=value;_status=null;});}),
      TextField(controller:_title,enabled:!_saving,maxLength:80,
        decoration:const InputDecoration(labelText:'File name')),
      TextField(controller:_body,enabled:!_saving,maxLength:30000,minLines:3,maxLines:6,
        decoration:InputDecoration(labelText:_sheet?'Paste rows from a spreadsheet':'Paste or write your text',
          helperText:_sheet?'New lines are rows. Tabs separate columns.':null,helperMaxLines:2)),
      if(_status!=null)Text(_status!,textAlign:TextAlign.center),
    ]),
    actions:[
      TextButton(onPressed:_saving?null:()=>Navigator.pop(context),child:const Text('Close')),
      FilledButton(onPressed:_saving?null:_save,child:Text(_saving?'Saving…':'Save')),
    ],
  );
}
