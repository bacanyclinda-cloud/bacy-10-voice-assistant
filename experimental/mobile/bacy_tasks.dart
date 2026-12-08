import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class BacyTask {
  const BacyTask({required this.id,required this.title,required this.due,
    this.repeat='none',this.done=false});
  final String id,title,repeat;
  final DateTime due;
  final bool done;
  Map<String,dynamic> toJson()=>{'id':id,'title':title,'due':due.toIso8601String(),'repeat':repeat,'done':done};
  factory BacyTask.fromJson(Map<String,dynamic> data)=>BacyTask(id:data['id'] as String,
    title:data['title'] as String,due:DateTime.parse(data['due'] as String),
    repeat:data['repeat'] as String? ?? 'none',done:data['done']==true);
  BacyTask complete(DateTime now){
    if(repeat=='none')return BacyTask(id:id,title:title,due:due,done:!done);
    final days=repeat=='weekly'?7:1;
    var next=DateTime(due.year,due.month,due.day+days,due.hour,due.minute);
    while(!next.isAfter(now)){next=DateTime(next.year,next.month,next.day+days,next.hour,next.minute);}
    return BacyTask(id:id,title:title,due:next,repeat:repeat);
  }
}
class BacyTaskStore {
  static const _storage=FlutterSecureStorage();
  static const _key='bacy_local_tasks_v1';
  Future<List<BacyTask>> load()async{
    final raw=await _storage.read(key:_key);
    if(raw==null)return [];
    return (jsonDecode(raw) as List).map((e)=>BacyTask.fromJson(Map<String,dynamic>.from(e as Map))).toList();
  }
  Future<void> save(List<BacyTask> tasks)=>_storage.write(key:_key,value:jsonEncode(tasks.map((e)=>e.toJson()).toList()));
}
class BacyTasksScreen extends StatefulWidget {
  const BacyTasksScreen({super.key,this.routines=false,this.activity=false});
  final bool routines,activity;
  @override
  State<BacyTasksScreen> createState()=>_BacyTasksScreenState();
}
class _BacyTasksScreenState extends State<BacyTasksScreen> {
  final _store=BacyTaskStore();
  List<BacyTask> _tasks=[];
  bool _loading=true,_busy=false,_failed=false;
  @override
  void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{final data=await _store.load();if(mounted)setState(()=>_tasks=data);}
    catch(_){if(mounted)setState(()=>_failed=true);}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _save(List<BacyTask> next)async{
    if(_busy||_failed)return;
    setState(()=>_busy=true);
    try{await _store.save(next);if(mounted)setState(()=>_tasks=next);}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not save changes.')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _create({BacyTask? original})async{
    final title=TextEditingController(text:original?.title??'');
    var due=original?.due??DateTime.now().add(const Duration(hours:1));
    var repeat=original?.repeat??(widget.routines?'daily':'none');
    final task=await showModalBottomSheet<BacyTask>(context:context,isScrollControlled:true,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>SafeArea(child:SingleChildScrollView(
        padding:EdgeInsets.fromLTRB(20,20,20,20+MediaQuery.viewInsetsOf(ctx).bottom),
        child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(original==null?'Create task':'Edit task',style:Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height:12),
          TextField(controller:title,maxLength:200,decoration:const InputDecoration(labelText:'What needs doing?')),
          ListTile(leading:const Icon(Icons.calendar_today_outlined),title:Text(_date(due)),onTap:()async{
            final now=DateTime.now();
            final day=await showDatePicker(context:ctx,initialDate:due.isBefore(DateTime(2020))?now:due,
              firstDate:DateTime(2020),lastDate:DateTime(2100));
            if(day==null||!ctx.mounted)return;
            final time=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(due));
            if(time==null||!ctx.mounted)return;
            refresh(()=>due=DateTime(day.year,day.month,day.day,time.hour,time.minute));
          }),
          DropdownButtonFormField<String>(initialValue:repeat,decoration:const InputDecoration(labelText:'Repeat'),
            items:const [DropdownMenuItem(value:'none',child:Text('Once')),DropdownMenuItem(value:'daily',child:Text('Daily')),DropdownMenuItem(value:'weekly',child:Text('Weekly'))],
            onChanged:(v){if(v!=null)refresh(()=>repeat=v);}),
          const SizedBox(height:16),
          FilledButton(onPressed:(){
            final text=title.text.trim();if(text.isEmpty)return;
            Navigator.pop(ctx,BacyTask(id:original?.id??DateTime.now().microsecondsSinceEpoch.toString(),
              title:text,due:due,repeat:repeat));
          },child:const Text('Save')),
        ])))));
    title.dispose();
    if(task==null||!mounted)return;
    await _save([..._tasks.where((t)=>t.id!=task.id),task]);
  }
  static String _date(DateTime date)=>'${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}  ${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
  Future<void> _delete(BacyTask task)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Delete task?'),content:Text(task.title),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes==true&&mounted)await _save(_tasks.where((t)=>t.id!=task.id).toList());
  }
  @override
  Widget build(BuildContext context){
    final now=DateTime.now();
    final visible=_tasks.where((t)=>widget.activity?!t.done&&!t.due.isAfter(now):widget.routines?t.repeat!='none':true).toList()
      ..sort((a,b)=>a.due.compareTo(b.due));
    return Scaffold(appBar:AppBar(title:Text(widget.activity?'Due activity':widget.routines?'Routines':'Tasks')),
      floatingActionButton:widget.activity?null:FloatingActionButton(onPressed:_loading||_busy||_failed?null:()=>_create(),child:const Icon(Icons.add)),
      body:ListView(padding:const EdgeInsets.all(16),children:[
        const Text('Stored privately on this device. Due activity is visible when you open BACY. Background notifications are not scheduled yet.'),
        if(_loading||_busy)const LinearProgressIndicator(),
        if(_failed)const ListTile(title:Text('Task storage could not be read. Existing data has not been changed.')),
        if(!_loading&&!_failed&&visible.isEmpty)const ListTile(title:Text('Nothing here yet')),
        for(final t in visible)ListTile(
          leading:Checkbox(value:t.done,onChanged:_busy?null:(_)=>_save(_tasks.map((e)=>e.id==t.id?e.complete(now):e).toList())),
          title:Text(t.title,style:TextStyle(decoration:t.done?TextDecoration.lineThrough:null)),
          subtitle:Text('${_date(t.due)} · ${t.repeat=='none'?'Once':t.repeat}${!t.done&&!t.due.isAfter(now)?' · Due':''}'),
          onTap:_busy?null:()=>_create(original:t),
          trailing:IconButton(tooltip:'Delete',onPressed:_busy?null:()=>_delete(t),icon:const Icon(Icons.delete_outline))),
      ]));
  }
}
