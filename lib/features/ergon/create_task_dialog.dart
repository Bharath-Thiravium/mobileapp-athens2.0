import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../services/ergon_service.dart';

class CreateTaskDialog extends StatefulWidget {
  const CreateTaskDialog({super.key, required this.service, required this.onSaved});
  final ErgonService service;
  final Future<void> Function() onSaved;
  @override State<CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends State<CreateTaskDialog> {
  final key = GlobalKey<FormState>();
  final title = TextEditingController(), description = TextEditingController();
  final start = TextEditingController(), due = TextEditingController();
  final tags = TextEditingController(), sla = TextEditingController(text: '1');
  final hours = TextEditingController(), progress = TextEditingController(text: '0');
  String type='ad-hoc', assignment='individual', priority='medium', status='assigned';
  bool reminders=true, followup=false, recurring=false, notifications=true, track=false, saving=false;

  Widget text(TextEditingController c,String label,{bool required=false,int lines=1})=>TextFormField(
    controller:c,maxLines:lines,validator:required?(v)=>(v==null||v.trim().isEmpty)?'$label is required':null:null,
    decoration:InputDecoration(labelText:required?'$label *':label,alignLabelWithHint:lines>1));
  Widget drop(String value,List<String> values,String label,ValueChanged<String> set)=>DropdownButtonFormField<String>(
    initialValue:value,decoration:InputDecoration(labelText:label),items:values.map((v)=>DropdownMenuItem(value:v,child:Text(_label(v)))).toList(),onChanged:(v)=>setState(()=>set(v!)));
  Widget pair(Widget a,Widget b)=>LayoutBuilder(builder:(_,s)=>s.maxWidth<620?Column(children:[a,const SizedBox(height:10),b]):Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:a),const SizedBox(width:10),Expanded(child:b)]));
  Widget section(String title,IconData icon,List<Widget> children)=>Container(width:double.infinity,margin:const EdgeInsets.only(bottom:12),decoration:_box(),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Padding(padding:const EdgeInsets.all(12),child:Row(children:[Container(padding:const EdgeInsets.all(6),decoration:BoxDecoration(color:const Color(0xFFEFF6FF),borderRadius:BorderRadius.circular(6)),child:Icon(icon,size:15,color:const Color(0xFF64748B))),const SizedBox(width:8),Text(title,style:const TextStyle(fontWeight:FontWeight.w700))])),const Divider(height:1),Padding(padding:const EdgeInsets.all(12),child:Column(children:children))]));

  @override Widget build(BuildContext context)=>Dialog(insetPadding:const EdgeInsets.all(8),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:950,maxHeight:850),child:Column(children:[
    Padding(padding:const EdgeInsets.all(14),child:Row(children:[const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Create Task',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),Text('Configure task ownership, schedule, controls, and tracking.',style:TextStyle(fontSize:10,color:Color(0xFF64748B)))])),IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))])),
    const Divider(height:1),Expanded(child:Form(key:key,child:SingleChildScrollView(padding:const EdgeInsets.all(14),child:Column(children:[
      section('Task Details',Icons.check_box_outlined,[LayoutBuilder(builder:(_,s)=>s.maxWidth<700?Column(children:[text(title,'Task Title',required:true),const SizedBox(height:10),drop(type,['ad-hoc','checklist','milestone','timed'],'Task Type',(v)=>type=v)]):Row(children:[Expanded(child:text(title,'Task Title',required:true)),const SizedBox(width:10),Expanded(child:drop(type,['ad-hoc','checklist','milestone','timed'],'Task Type',(v)=>type=v)),const SizedBox(width:10),Expanded(child:DropdownButtonFormField<String>(items:[],onChanged:null,decoration:const InputDecoration(labelText:'Category',hintText:'Select category')))])),const SizedBox(height:10),text(description,'Description',lines:3)]),
      section('Assignment & Schedule',Icons.calendar_month_outlined,[pair(DropdownButtonFormField<String>(items:[],onChanged:null,decoration:const InputDecoration(labelText:'Assign To',hintText:'Select assignee')),drop(assignment,['individual','department','project'],'Assignment Type',(v)=>assignment=v)),const SizedBox(height:10),pair(text(start,'Start Date (YYYY-MM-DD)'),text(due,'Due Date (YYYY-MM-DD)',required:true)),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Reminder Settings'),subtitle:const Text('Send reminders'),value:reminders,onChanged:(v)=>setState(()=>reminders=v))]),
      section('Task Configuration',Icons.tune,[pair(DropdownButtonFormField<String>(items:[],onChanged:null,decoration:const InputDecoration(labelText:'Department',hintText:'Select department')),pair(drop(priority,['low','medium','high'],'Priority',(v)=>priority=v),drop(status,['assigned','in_progress','completed','cancelled','suspended'],'Status',(v)=>status=v))),const SizedBox(height:10),text(tags,'Tags')]),
      section('Timeline & Progress',Icons.bar_chart,[pair(text(sla,'SLA'),text(hours,'Estimated Hours')),const SizedBox(height:10),pair(text(progress,'Progress %'),DropdownButtonFormField<String>(items:[],onChanged:null,decoration:const InputDecoration(labelText:'Dependencies',hintText:'Select dependency')))]),
      section('Additional Options',Icons.tune,[LayoutBuilder(builder:(_,s)=>Wrap(spacing:10,runSpacing:4,children:[_toggle('Follow-up Required',followup,(v)=>followup=v,s.maxWidth),_toggle('Recurring Task',recurring,(v)=>recurring=v,s.maxWidth),_toggle('Notifications',notifications,(v)=>notifications=v,s.maxWidth),_toggle('Track Time',track,(v)=>track=v,s.maxWidth)]))]),
    ])))),
    Container(padding:const EdgeInsets.all(14),decoration:const BoxDecoration(border:Border(top:BorderSide(color:Color(0xFFE2E8F0)))),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[OutlinedButton(onPressed:saving?null:()=>Navigator.pop(context),child:const Text('Cancel')),const SizedBox(width:8),FilledButton(onPressed:saving?null:_save,child:Text(saving?'Saving Task...':'Save Task'))]))
  ])));

  Widget _toggle(String label,bool value,ValueChanged<bool> change,double width)=>SizedBox(width:width<650?width:(width-20)/3,child:SwitchListTile(contentPadding:const EdgeInsets.symmetric(horizontal:8),title:Text(label,style:const TextStyle(fontSize:12)),value:value,onChanged:(v)=>setState(()=>change(v))));
  Future<void> _save()async{if(!(key.currentState?.validate()??false))return;setState(()=>saving=true);try{await widget.service.createTask({'title':title.text.trim(),'description':description.text.trim(),'task_type':type,'planned_date':start.text.trim().isEmpty?null:start.text.trim(),'due_date':due.text.trim(),'priority':priority,'status':status,'progress':int.tryParse(progress.text)??0,'sla_hours':double.tryParse(sla.text)??1,'followup_required':followup,'reminder_notifications':reminders&&notifications,'track_time':track,'is_recurring':recurring});await widget.onSaved();if(mounted)Navigator.pop(context);}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}finally{if(mounted)setState(()=>saving=false);}}
  String _label(String v)=>v.split('-').expand((x)=>x.split('_')).map((x)=>x.isEmpty?'':x[0].toUpperCase()+x.substring(1)).join(' ');
  @override void dispose(){for(final c in [title,description,start,due,tags,sla,hours,progress]){c.dispose();}super.dispose();}
}
BoxDecoration _box()=>BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFE2E8F0)),borderRadius:BorderRadius.circular(7));
