import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/safety_observation_service.dart';

class SafetyObservationScreen extends StatefulWidget {
  const SafetyObservationScreen({super.key});
  @override
  State<SafetyObservationScreen> createState() => _SafetyObservationScreenState();
}

class _SafetyObservationScreenState extends State<SafetyObservationScreen> {
  late final SafetyObservationService service;
  List<Map<String, dynamic>> rows = const [];
  int tab = 1;
  bool loading = true;
  String search = '', statusFilter = '', severityFilter = '', slaFilter = '';
  @override
  void initState() { super.initState(); service = SafetyObservationService(context.read<AuthProvider>().api); load(); }
  Future<void> load() async { setState(() => loading = true); try { rows = await service.observations(); } on ApiException catch (e) { if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); } } finally { if (mounted) setState(() => loading = false); } }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
    Row(children: [const Expanded(child: Text('Safety Observations', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))), FilledButton.icon(onPressed: () => setState(() => tab = 2), icon: const Icon(Icons.add, size: 15), label: const Text('New Observation'))]),
    const SizedBox(height: 16),
    Row(children: [
      _SafetyTab('Dashboard', tab == 0, () => setState(() => tab = 0)),
      _SafetyTab('All Observations', tab == 1, () => setState(() => tab = 1)),
      _SafetyTab('Create Observation', tab == 2, () => setState(() => tab = 2)),
    ]),
    const Divider(), const SizedBox(height: 14),
    if (tab == 0) _dashboard() else if (tab == 1) _list() else SafetyObservationForm(service: service, onDone: () { setState(() => tab = 1); load(); })
  ]);

  Widget _dashboard() {
    final open = rows.where((r) => '${r['observationStatus']}' == 'open').length;
    final closed = rows.where((r) => '${r['observationStatus']}' == 'closed').length;
    final overdue = rows.where((r) => r['is_overdue'] == true).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Daily visibility into safety risks, SLA, and closure performance', style: TextStyle(color: Color(0xFF64748B))), const SizedBox(height: 16),
      Container(padding: const EdgeInsets.all(14), decoration: _box(), child: const Wrap(spacing: 12, children: [Text('Period: Last 30 days'), Text('Status: All'), Text('Severity: All'), Text('SLA: All')])), const SizedBox(height: 16),
      LayoutBuilder(builder: (_, s) { final w = s.maxWidth >= 700 ? (s.maxWidth - 36) / 4 : (s.maxWidth - 12) / 2; return Wrap(spacing: 12, runSpacing: 12, children: [
        _stat('Total Observations', rows.length, Icons.shield_outlined, const Color(0xFF1677FF), w), _stat('Open', open, Icons.schedule, const Color(0xFF1677FF), w),
        _stat('Overdue', overdue, Icons.warning_amber, const Color(0xFFFF4D4F), w), _stat('Closed', closed, Icons.check_circle_outline, const Color(0xFF52C41A), w)
      ]); }), const SizedBox(height: 16),
      Row(children: [Expanded(child: _emptyCard('Top Risk Locations', 'No data available')), const SizedBox(width: 12), Expanded(child: _emptyCard('Recent Activity', loading ? 'Loading...' : 'No recent activity'))])
    ]);
  }
  Widget _list() {
    final filtered = rows.where((row) {
      final location = '${row['workLocation'] ?? row['location'] ?? ''}'.toLowerCase();
      final type = '${row['typeOfObservation'] ?? row['type'] ?? ''}'.toLowerCase();
      final status = '${row['observationStatus'] ?? row['status'] ?? ''}'.toLowerCase();
      final severity = '${row['severity'] ?? ''}'.toLowerCase();
      return (search.isEmpty || location.contains(search.toLowerCase()) || type.contains(search.toLowerCase())) &&
          (statusFilter.isEmpty || status == statusFilter) &&
          (severityFilter.isEmpty || severity == severityFilter) &&
          (slaFilter.isEmpty || '${row['sla_status'] ?? row['sla'] ?? ''}'.toLowerCase() == slaFilter);
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(left: 2, bottom: 10), child: Text('Home  /  Safety Observations', style: TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => _showExportNotice(), icon: const Icon(Icons.download_outlined, size: 15), label: const Text('Export CSV')),
        FilledButton.icon(onPressed: () => setState(() => tab = 2), icon: const Icon(Icons.add, size: 15), label: const Text('New Observation')),
      ]),
      const SizedBox(height: 10),
      Container(padding: const EdgeInsets.all(12), decoration: _box(), child: LayoutBuilder(builder: (_, box) {
        final compact = box.maxWidth < 620;
        final searchField = SizedBox(width: compact ? box.maxWidth : 250, height: 38, child: TextField(onChanged: (value) => setState(() => search = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 16), hintText: 'Search location or type...', isDense: true)));
        return Wrap(spacing: 12, runSpacing: 8, children: [
          searchField,
          _filter('All Status', statusFilter, const {'': 'All Status', 'open': 'Open', 'closed': 'Closed'}, (value) => setState(() => statusFilter = value ?? '')),
          _filter('All Severity', severityFilter, const {'': 'All Severity', 'low': 'Low', 'medium': 'Medium', 'high': 'High', 'critical': 'Critical'}, (value) => setState(() => severityFilter = value ?? '')),
          _filter('All SLA', slaFilter, const {'': 'All SLA', 'on_track': 'On track', 'overdue': 'Overdue'}, (value) => setState(() => slaFilter = value ?? '')),
        ]);
      })),
      const SizedBox(height: 12),
      Container(decoration: _box(), child: loading ? const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())) : filtered.isEmpty ? const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('No observations found.'))) : Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
          headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)), headingRowHeight: 38, dataRowMinHeight: 48, dataRowMaxHeight: 54, columnSpacing: 22,
          headingTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          columns: const [DataColumn(label: Text('Date')), DataColumn(label: Text('Location')), DataColumn(label: Text('Type')), DataColumn(label: Text('Severity')), DataColumn(label: Text('Status')), DataColumn(label: Text('SLA')), DataColumn(label: Text('Assigned To')), DataColumn(label: Text('Actions'))],
          rows: filtered.map((row) => DataRow(cells: [
            DataCell(_small('${row['date'] ?? row['created_at'] ?? ''}')),
            DataCell(_small('${row['workLocation'] ?? row['location'] ?? '—'}')),
            DataCell(_small('${row['typeOfObservation'] ?? row['type'] ?? '—'}')),
            DataCell(_tag('${row['severity'] ?? '—'}')),
            DataCell(_tag('${row['observationStatus'] ?? row['status'] ?? 'open'}')),
            DataCell(_small('${row['sla_status'] ?? row['sla'] ?? '—'}')),
            DataCell(_small('${row['correctiveActionAssignedTo'] ?? row['assigned_to'] ?? '—'}')),
            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
              TextButton(onPressed: () => _showObservation(row), child: const Text('View')),
              TextButton.icon(onPressed: () => setState(() => tab = 2), icon: const Icon(Icons.edit_outlined, size: 14), label: const Text('Edit')),
              TextButton.icon(
                  onPressed: () => _confirmDelete(row),
                  icon: const Icon(Icons.delete_outline, size: 14),
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                  label: const Text('Delete')),
            ])),
          ])).toList(),
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [Text('${filtered.length} records', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))), const Spacer(), const Icon(Icons.chevron_left, size: 17, color: Color(0xFF94A3B8)), Container(width: 25, height: 25, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(4)), child: const Text('1', style: TextStyle(fontSize: 11, color: Colors.white))), const Icon(Icons.chevron_right, size: 17, color: Color(0xFF94A3B8))])),
      ])),
    ]);
  }
  Widget _filter(String hint, String value, Map<String, String> options, ValueChanged<String?> onChanged) => SizedBox(width: 165, height: 38, child: DropdownButtonFormField<String>(initialValue: value, isExpanded: true, decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9)), items: options.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value, style: const TextStyle(fontSize: 11)))).toList(), onChanged: onChanged));
  Widget _small(String value) => SizedBox(width: 130, child: Text(value, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)));
  Widget _tag(String value) {
    final lower = value.toLowerCase();
    final color = lower.contains('critical') || lower.contains('high') || lower.contains('overdue') ? Colors.red : lower.contains('medium') || lower.contains('open') ? Colors.orange : lower.contains('closed') || lower.contains('low') ? Colors.green : Colors.blueGrey;
    return Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(4)), child: Text(value.replaceAll('_', ' ').toUpperCase(), style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600)));
  }
  void _showExportNotice() => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV export is available in the web portal.')));
  Future<void> _confirmDelete(Map<String, dynamic> row) async {
    final id = row['id'] ?? row['observation_id'];
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This observation cannot be deleted because its ID is missing.')));
      return;
    }
    final confirmed = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete observation?'),
      content: const Text('This permanently removes the safety observation.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)), child: const Text('Delete')),
      ],
    )) ?? false;
    if (!confirmed) return;
    try {
      await service.delete(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Safety observation deleted.')));
        load();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
  void _showObservation(Map<String, dynamic> row) => showDialog(context: context, builder: (_) => AlertDialog(title: const Text('Safety Observation'), content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [for (final entry in row.entries.where((entry) => entry.value != null && '${entry.value}'.isNotEmpty).take(12)) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 150, child: Text(entry.key.replaceAll('_', ' '), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),), Expanded(child: Text('${entry.value}', style: const TextStyle(fontSize: 11)))]))])), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]));
  Widget _stat(String t, int v, IconData i, Color c, double w) => Container(width: w, height: 82, padding: const EdgeInsets.all(15), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))), const Spacer(), Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 5), Text('$v', style: TextStyle(color: c, fontSize: 17))]) ]));
  Widget _emptyCard(String title, String text) => Container(height: 145, decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.all(14), child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))), const Divider(height: 1), Expanded(child: Center(child: Text(text))) ]));
}

class SafetyObservationForm extends StatefulWidget {
  const SafetyObservationForm({super.key, required this.service, required this.onDone});
  final SafetyObservationService service; final VoidCallback onDone;
  @override State<SafetyObservationForm> createState() => _SafetyObservationFormState();
}

class _SafetyObservationFormState extends State<SafetyObservationForm> {
  final formKey = GlobalKey<FormState>(); final values = <String,dynamic>{'typeOfObservation':'unsafe_act','severity':'low','likelihood':'rare','observationStatus':'open'};
  final textControllers = <String, TextEditingController>{};
  XFile? image; Uint8List? imageBytes; Map<String,dynamic>? analysis; final comment = TextEditingController(); bool analyzing=false; bool saving=false;
  @override void dispose(){ comment.dispose(); for(final controller in textControllers.values){controller.dispose();} super.dispose(); }
  Future<void> pick() async { final picked=await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1600); if(picked!=null){ final bytes=await picked.readAsBytes(); setState((){image=picked;imageBytes=bytes;analysis=null;}); } }
  Future<void> runAI({bool withComment=false}) async { if(image==null||imageBytes==null){_msg('Upload an observation image first.');return;} if(withComment&&comment.text.trim().isEmpty){_msg('Describe the unsafe condition first.');return;} final prompt=comment.text.trim(); setState(()=>analyzing=true); try { final result=await widget.service.analyze(imageBytes!,image!.name,comment: prompt.isEmpty?null:prompt); if(mounted)setState((){analysis=result;_applyAiValues(result);}); } on ApiException catch(e){_msg(e.message);} finally {if(mounted)setState(()=>analyzing=false);} }
  TextEditingController _controller(String key)=>textControllers.putIfAbsent(key,()=>TextEditingController(text:'${values[key]??''}'));
  void _applyAiValues(Map<String,dynamic> result){
    dynamic pick(List<String> keys){for(final key in keys){final value=result[key];if(value!=null&&'$value'.trim().isNotEmpty)return value;}return null;}
    void fill(String field,List<String> keys,[dynamic fallback]){final value=pick(keys)??fallback;if(value==null||'$value'.trim().isEmpty)return;final text='$value';values[field]=text;_controller(field).text=text;}
    values['aiMarkedHazardImage']=result['annotated_image']??result['processed_image']??'';
    fill('safetyObservationFound',['description','safety_observation_found','observation','detected_description'],comment.text.trim());
    fill('unsafeConditionType',['violation','observation_type','unsafe_condition','hazard_type']);
    fill('workLocation',['location','work_location','site']);
    fill('potentialConsequences',['potential_consequences','consequences','impact']);
    fill('correctiveAction',['recommendation','corrective_action','recommended_action']);
    fill('rootCauseAnalysis',['root_cause','root_cause_analysis','cause']);
    fill('riskMatrixScore',['risk_matrix_score','risk_score']);
    fill('riskRating',['risk_rating']);
    fill('affectedPersonCount',['affected_person_count','people_at_risk']);
    final severity='${pick(['severity','risk_level'])??values['severity']}'.toLowerCase();
    values['severity']=['low','medium','high','critical'].contains(severity)?severity:'high';
    final likelihood='${pick(['likelihood','probability'])??values['likelihood']}'.toLowerCase();
    if(['rare','unlikely','possible','likely','almost_certain'].contains(likelihood))values['likelihood']=likelihood;
  }
  void _msg(String t)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  Uint8List? annotated(){ final raw='${analysis?['annotated_image']??analysis?['processed_image']??''}'; if(!raw.startsWith('data:image'))return null; try{return base64Decode(raw.split(',').last);}catch(_){return null;} }
  @override Widget build(BuildContext context)=>Form(key:formKey,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Create Safety Observation',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:4),
    const Text('Report an unsafe act or condition, attach evidence, and assess the risk.',style:TextStyle(fontSize:11,color:Color(0xFF64748B))),const SizedBox(height:14),
    _section('Observation details',[
      _drop('Type of Observation','typeOfObservation',['unsafe_act','unsafe_condition','safe_observation']),
      _field('Work Location','workLocation',required:true),
      _field('Unsafe Act / Unsafe Condition','unsafeConditionType'),
      _wide(_field('Safety Observation Found','safetyObservationFound',lines:4,required:true)),
    ]),
    _section('Upload observation evidence',[
      _wide(_photoCard()),
      _wide(TextField(controller:comment,maxLines:3,decoration:const InputDecoration(labelText:'Describe the violation & risk area',hintText:'Example: Person standing below a suspended load without a helmet.'))),
      _wide(Wrap(spacing:8,runSpacing:8,children:[
        FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:const Color(0xFFEF4444)),onPressed:analyzing?null:()=>runAI(),icon:const Icon(Icons.warning_amber_rounded),label:const Text('Analyze violation')),
        OutlinedButton.icon(onPressed:analyzing?null:()=>runAI(withComment:true),icon:const Icon(Icons.refresh),label:const Text('Re-analyze with comment')),
      ])),
      if(analyzing)_wide(const Padding(padding:EdgeInsets.symmetric(vertical:12),child:LinearProgressIndicator())),
      if(analysis!=null)_wide(_violationPreview()),
    ]),
    _section('Risk assessment',[
      _drop('Severity','severity',['low','medium','high','critical']),
      _drop('Likelihood','likelihood',['rare','unlikely','possible','likely','almost_certain']),
      _field('Risk Matrix Score','riskMatrixScore'),
      _field('Risk Rating','riskRating'),
      _field('Affected Person Count','affectedPersonCount'),
      _wide(_field('Potential Consequences','potentialConsequences',lines:3)),
      _drop('Environmental Impact','environmentalImpact',['select environmental impact','none','low','medium','high']),
      _drop('Property Damage Potential','propertyDamagePotential',['select property damage potential','none','low','medium','high']),
      _wide(_field('Corrective Action Required','correctiveAction',lines:3)),
      _wide(_field('Root Cause Analysis','rootCauseAnalysis',lines:3)),
    ]),
    _section('Observation status',[
      _drop('Status','observationStatus',['open','in_progress','pending_verification','closed']),
      _field('Reported By','reportedBy'),
      _wide(_field('User Comments / Context','userComments',lines:3)),
      _wide(_workflowNotice()),
    ]),
    Row(mainAxisAlignment:MainAxisAlignment.end,children:[OutlinedButton(onPressed:analysis==null?null:()=>setState(()=>_applyAiValues(analysis!)),child:const Text('Auto-fill Actions')),const SizedBox(width:8),FilledButton(onPressed:saving?null:submit,child:Text(saving?'Creating...':'Create Safety Observation'))]),const SizedBox(height:30)
  ]));
  Widget _wide(Widget child)=>_SafetyWide(child);
  Widget _workflowNotice()=>Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:const Color(0xFFE6F4FF),border:Border.all(color:const Color(0xFF91CAFF)),borderRadius:BorderRadius.circular(4)),child:const Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.info,color:Color(0xFF1677FF),size:16),SizedBox(width:7),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Workflow actions are required before save',style:TextStyle(color:Color(0xFF0958D9),fontWeight:FontWeight.w700,fontSize:11)),SizedBox(height:2),Text('Use Auto-fill to assign site coordination, corrective and verification actions from the current AI result.',style:TextStyle(fontSize:10,color:Color(0xFF4169A5)))]))]));
  Widget _photoCard()=>Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFF8FAFC),border:Border.all(color:const Color(0xFFCBD5E1)),borderRadius:BorderRadius.circular(6)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Observation Photo',style:TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:4),
    Text('Upload a clear image of the unsafe condition for violation analysis.',style:TextStyle(fontSize:10,color:Colors.blueGrey.shade600)),const SizedBox(height:10),
    OutlinedButton.icon(onPressed:pick,icon:const Icon(Icons.upload_file_outlined),label:Text(image==null?'Choose photo': 'Replace photo')),
    if(imageBytes!=null)...[const SizedBox(height:10),ClipRRect(borderRadius:BorderRadius.circular(4),child:Image.memory(imageBytes!,height:150,width:190,fit:BoxFit.cover))]
  ]));
  /* Widget _violationPreview(){
    final detected=annotated()??imageBytes;
    final violation='${analysis?['violation']??analysis?['observation_type']??'Unsafe condition detected'}';
    final confidence=analysis?['confidence']??analysis?['confidence_score'];
    return Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFE2E8F0)),borderRadius:BorderRadius.circular(6)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Expanded(child:Text('AI Detection Summary',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700))),if(confidence!=null)_summaryChip('Confidence ${confidence is num ? '${(confidence*100).round()}%' : confidence}',const Color(0xFFFFF7E6),const Color(0xFFD48806))]),
      const SizedBox(height:8),
      Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),decoration:BoxDecoration(color:const Color(0xFFFFF1F0),border:Border.all(color:const Color(0xFFFFA39E)),borderRadius:BorderRadius.circular(5)),child:Row(children:[const Icon(Icons.warning_amber_rounded,size:15,color:Color(0xFFCF1322)),const SizedBox(width:5),const Expanded(child:Text('VIOLATION DETECTED — Annotated Image',style:TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:Color(0xFFCF1322))),const Text('Red boxes = violations',style:TextStyle(fontSize:9,color:Color(0xFFCF1322)))])),
      const SizedBox(height:7),
      Container(width:double.infinity,decoration:BoxDecoration(color:const Color(0xFFF8FAFC),border:Border.all(color:const Color(0xFFFF4D4F)),borderRadius:BorderRadius.circular(5)),child:detected==null?const SizedBox(height:180,child:Center(child:Text('No annotated image returned'))):Padding(padding:const EdgeInsets.all(8),child:Center(child:Image.memory(detected,height:340,fit:BoxFit.contain))),
      const SizedBox(height:7),
      Wrap(spacing:7,runSpacing:5,children:[_legend('Red box = Violation',const Color(0xFFFFE7E7),const Color(0xFFFF4D4F)),_legend('Orange box = Hazard zone',const Color(0xFFFFF7E6),const Color(0xFFFFA940)),_legend('Green box = Detected safe PPE',const Color(0xFFF6FFED),const Color(0xFF52C41A))]),
      const SizedBox(height:8),
      Container(width:double.infinity,padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:const Color(0xFFFFF1F0),border:Border.all(color:const Color(0xFFFFCCC7)),borderRadius:BorderRadius.circular(5)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Critical Hazard',style:TextStyle(fontSize:10,color:Color(0xFFCF1322))),Text(violation,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:Color(0xFF7F1D1D)))])
    ]));
  }
  Widget _summaryChip(String text,Color background,Color foreground)=>Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:4),decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(4)),child:Text(text,style:TextStyle(fontSize:9,color:foreground)));
  Widget _legend(String text,Color background,Color dot)=>Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:4),decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(4)),child:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:7,height:7,decoration:BoxDecoration(color:dot,shape:BoxShape.circle)),const SizedBox(width:4),Text(text,style:TextStyle(fontSize:9,color:dot))]));
  */
  Widget _violationPreview() {
    final Uint8List? detected = annotated() ?? imageBytes;
    final detections = _detections();
    final hasDangerZone = detections.any((d) =>
        '${d['label']}'.toLowerCase().contains('person') ||
        '${d['label']}'.toLowerCase().contains('suspended') ||
        '${d['label']}'.toLowerCase().contains('load'));
    final dangerMessage = _dangerMessage(detections);
    final confidence = analysis?['confidence'] ?? analysis?['confidence_score'];
    final violation = '${analysis?['violation'] ?? analysis?['primary_hazard']?['name'] ?? analysis?['observation_type'] ?? 'Unsafe condition detected'}';
    final riskLevel = '${analysis?['risk_level'] ?? analysis?['severity'] ?? values['severity'] ?? ''}';
    final observationType = '${analysis?['observation_type'] ?? values['typeOfObservation'] ?? ''}'.replaceAll('_', ' ');
    final classification = '${analysis?['classification'] ?? values['classification'] ?? ''}';

    // PPE assessment lists
    final ppeAssessment = _listOf('ppe_assessment');
    final detected_ = ppeAssessment.where((p) => '${p['status']}'.toUpperCase() == 'DETECTED').toList();
    final missing_ = ppeAssessment.where((p) => '${p['status']}'.toUpperCase() == 'MISSING').toList();
    final notVisible_ = ppeAssessment.where((p) => ['NOT_VISIBLE','UNCERTAIN'].contains('${p['status']}'.toUpperCase())).toList();

    // Violations, danger boxes, detections
    final violations = _listOf('violations');
    final dangerBoxes = _listOf('danger_boxes');

    // Hazard intelligence
    final predictedHazards = _stringList(['predicted_hazards', 'predictive_hazards']);
    final missingControls = _stringList(['missing_controls']);
    final rootCauses = _stringList(['root_causes']);
    final similarIncidents = _listOf('similar_incidents');
    final hasCapa = _listOf('corrective_preventive_action').isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Header row ──
        Row(children: [
          const Expanded(child: Text('AI Detection Summary',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          if (confidence != null)
            _aiTag('Confidence ${_confidenceLabel(confidence)}',
                const Color(0xFFFFF7E6), const Color(0xFFD48806)),
        ]),
        const SizedBox(height: 8),

        // ── Critical hazard box ──
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              border: Border.all(color: const Color(0xFFFECACA)),
              borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Critical Hazard', style: TextStyle(fontSize: 9, color: Color(0xFFCF1322))),
            Row(children: [
              Expanded(child: Text(violation,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
              if (confidence != null)
                _aiTag(_confidenceLabel(confidence),
                    const Color(0xFFFEE2E2), const Color(0xFFDC2626)),
            ]),
          ]),
        ),
        const SizedBox(height: 8),

        // ── Risk level / Observation type / Classification ──
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (riskLevel.isNotEmpty)
            _resultField('Risk Level', riskLevel,
                const Color(0xFFFFF7ED), const Color(0xFFFED7AA)),
          if (observationType.isNotEmpty)
            _resultField('Observation Type', observationType,
                const Color(0xFFEFF6FF), const Color(0xFFBFDBFE)),
          if (classification.isNotEmpty)
            _resultField('Classification', classification,
                const Color(0xFFF0FDF4), const Color(0xFFBBF7D0)),
        ]),
        const SizedBox(height: 8),

        // ── PPE assessment ──
        if (ppeAssessment.isNotEmpty) ...[
          if (detected_.isNotEmpty) ...[
            const Text('PPE Verified', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 5, children: detected_.map((p) {
              final conf = p['confidence'];
              final label = '${p['item'] ?? ''} detected${conf is num ? ' - ${_confidenceLabel(conf)}' : ''}';
              return _aiTag(label, const Color(0xFFF0FDF4), const Color(0xFF16A34A));
            }).toList()),
            const SizedBox(height: 8),
          ],
          if (notVisible_.isNotEmpty) ...[
            const Text('Unable to Assess', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 5, children: notVisible_.map((p) =>
                _aiTag('${p['item'] ?? ''} not visible',
                    const Color(0xFFFAFAFA), const Color(0xFF6B7280))).toList()),
            const SizedBox(height: 8),
          ],
          if (missing_.isNotEmpty) ...[
            const Text('Confirmed Missing PPE',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 5, children: missing_.map((p) {
              final conf = p['confidence'];
              final label = '${p['item'] ?? ''} missing${conf is num ? ' - ${_confidenceLabel(conf)}' : ''}';
              return _aiTag(label, const Color(0xFFFEE2E2), const Color(0xFFDC2626));
            }).toList()),
            const SizedBox(height: 8),
          ],
        ],

        // ── Violations + danger boxes ──
        Wrap(spacing: 6, runSpacing: 5, children: [
          if (violations.isEmpty && dangerBoxes.isEmpty)
            _aiTag('No confirmed PPE violation', const Color(0xFFF0FDF4), const Color(0xFF16A34A))
          else ...[
            ...violations.map((v) {
              final label = '${v['violation'] ?? v['description'] ?? v['type'] ?? 'Violation'}';
              final conf = v['confidence'];
              final text = conf is num ? '$label - ${_confidenceLabel(conf)}' : label;
              final isCritical = '${v['severity']}'.toLowerCase() == 'critical' ||
                  '${v['severity']}'.toLowerCase() == 'high';
              return _aiTag(text,
                  isCritical ? const Color(0xFFFEE2E2) : const Color(0xFFFFF7ED),
                  isCritical ? const Color(0xFFDC2626) : const Color(0xFFD97706));
            }),
            ...dangerBoxes.map((b) {
              final conf = b['confidence'];
              final text = '${b['label'] ?? ''} - ${conf is num ? _confidenceLabel(conf) : ''}';
              return _aiTag(text, const Color(0xFFFEE2E2), const Color(0xFFDC2626));
            }),
          ],
        ]),
        const SizedBox(height: 8),

        // ── Annotated image with overlays ──
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
              color: Colors.black,
              border: Border.all(color: const Color(0xFFFF4D4F), width: 2),
              borderRadius: BorderRadius.circular(5)),
          child: detected == null
              ? const SizedBox(height: 220,
                  child: Center(child: Text('No annotated image returned',
                      style: TextStyle(color: Colors.white))))
              : ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(children: [
                    Image.memory(detected, width: double.infinity, fit: BoxFit.fitWidth),
                    if (hasDangerZone)
                      Positioned.fill(child: CustomPaint(painter: _DangerZonePainter())),
                    if (detections.isNotEmpty)
                      Positioned.fill(child: CustomPaint(painter: _DetectionLabelPainter(detections))),
                    if (dangerMessage != null)
                      Positioned(top: 10, right: 10, child: _DangerBanner(dangerMessage)),
                    if (hasDangerZone)
                      Positioned(
                          bottom: 48, left: 0, right: 0,
                          child: Center(
                              child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  color: Colors.red.withValues(alpha: 0.85),
                                  child: const Text('DANGER ZONE  DO NOT ENTER',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.white, fontSize: 10,
                                          fontWeight: FontWeight.w900, letterSpacing: 1))))),
                  ]),
                ),
        ),
        const SizedBox(height: 8),

        // ── Legend ──
        Wrap(spacing: 7, runSpacing: 5, children: [
          _aiTag('Red box = Violation', const Color(0xFFFFE7E7), const Color(0xFFFF4D4F)),
          _aiTag('Orange box = Hazard zone', const Color(0xFFFFF7E6), const Color(0xFFFFA940)),
          _aiTag('Green box = Safe PPE', const Color(0xFFF6FFED), const Color(0xFF52C41A)),
        ]),
        const SizedBox(height: 8),

        // ── Hazard intelligence: predicted hazards / missing controls / root causes ──
        if (predictedHazards.isNotEmpty || missingControls.isNotEmpty || rootCauses.isNotEmpty)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (predictedHazards.isNotEmpty)
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Hazard prediction',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Wrap(spacing: 5, runSpacing: 4, children: predictedHazards
                    .map((h) => _aiTag(h, const Color(0xFFFEE2E2), const Color(0xFFDC2626))).toList()),
              ])),
            if (predictedHazards.isNotEmpty && missingControls.isNotEmpty)
              const SizedBox(width: 8),
            if (missingControls.isNotEmpty)
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Missing controls',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Wrap(spacing: 5, runSpacing: 4, children: missingControls
                    .map((c) => _aiTag(c, const Color(0xFFFFF7ED), const Color(0xFFD97706))).toList()),
              ])),
            if (missingControls.isNotEmpty && rootCauses.isNotEmpty)
              const SizedBox(width: 8),
            if (rootCauses.isNotEmpty)
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Root causes',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Wrap(spacing: 5, runSpacing: 4, children: rootCauses
                    .map((r) => _aiTag(r, const Color(0xFFEFF6FF), const Color(0xFF2563EB))).toList()),
              ])),
          ]),
        if (predictedHazards.isNotEmpty || missingControls.isNotEmpty || rootCauses.isNotEmpty)
          const SizedBox(height: 8),

        // ── Similar incidents / repeat occurrence ──
        if (similarIncidents.isNotEmpty) ...[
          const Text('Repeat occurrence tracking',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Wrap(spacing: 6, runSpacing: 5, children: similarIncidents.map((i) {
            final title = '${i['title'] ?? ''}';
            final count = i['count'];
            final period = '${i['period'] ?? ''}';
            return _aiTag('$title: $count in $period',
                const Color(0xFFF5F3FF), const Color(0xFF7C3AED));
          }).toList()),
          const SizedBox(height: 8),
        ],

        // ── CAPA drafted notice ──
        if (hasCapa)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
                color: const Color(0xFFF6FFED),
                border: Border.all(color: const Color(0xFF95DE64)),
                borderRadius: BorderRadius.circular(4)),
            child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.verified_outlined, color: Color(0xFF389E0D), size: 16),
              SizedBox(width: 6),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('CAPA workflow populated',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF237804))),
                SizedBox(height: 2),
                Text('AI actions have been placed into separate containment, area control, corrective, preventive, and verification sections for review and editing.',
                    style: TextStyle(fontSize: 9, color: Color(0xFF389E0D))),
              ])),
            ]),
          ),
      ]),
    );
  }

  /// Parses the detections list from the API response.
  /// Supports both [{label, confidence, bbox}] and flat keys.
  List<Map<String, dynamic>> _detections() {
    final raw = analysis?['detections'] ?? analysis?['objects'] ?? analysis?['detected_objects'];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    // Fallback: build a single entry from top-level fields
    final label = analysis?['violation'] ?? analysis?['observation_type'];
    if (label != null) {
      return [{'label': '$label', 'confidence': analysis?['confidence'] ?? analysis?['confidence_score']}];
    }
    return const [];
  }

  /// Returns a danger message when a suspended load + person combo is detected.
  String? _dangerMessage(List<Map<String, dynamic>> detections) {
    final labels = detections.map((d) => '${d['label']}'.toLowerCase()).toList();
    final hasPerson = labels.any((l) => l.contains('person') || l.contains('worker'));
    final hasSuspended = labels.any((l) =>
        l.contains('suspended') || l.contains('load') || l.contains('crane') || l.contains('lift'));
    if (hasPerson && hasSuspended) return 'PERSON UNDER\nSUSPENDED LOAD';
    final hasElectrical = labels.any((l) => l.contains('electrical') || l.contains('wire') || l.contains('cable'));
    if (hasPerson && hasElectrical) return 'ELECTRICAL\nHAZARD ZONE';
    if (hasPerson) return 'UNSAFE\nCONDITION';
    return null;
  }
  List<Map<String, dynamic>> _listOf(String key) {
    final raw = analysis?[key];
    if (raw is List) return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    return const [];
  }

  List<String> _stringList(List<String> keys) {
    for (final key in keys) {
      final raw = analysis?[key];
      if (raw is List) return raw.map((e) => '$e').where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }


  String _confidenceLabel(dynamic value) {
    if (value is num) {
      final percent = value <= 1 ? (value * 100).round() : value.round();
      return '$percent%';
    }
    return '$value';
  }

  Widget _aiTag(String text, Color background, Color foreground) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(fontSize: 9, color: foreground)));
  Widget _resultField(String label, String value, Color background, Color border) => Container(
      width: 250,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: background, border: Border.all(color: border), borderRadius: BorderRadius.circular(4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
      ]));
  Widget _section(String title,List<Widget> children)=>Container(margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(15),decoration:_box(),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:3),const Divider(),LayoutBuilder(builder:(_,s)=>Wrap(spacing:12,runSpacing:12,children:children.map((w)=>SizedBox(width:w is _SafetyWide||w is Image||w is Padding||w is Wrap||w is TextField||w is OutlinedButton||w is FilledButton?s.maxWidth:s.maxWidth>=700?(s.maxWidth-12)/2:s.maxWidth,child:w)).toList()))]));
  Widget _field(String l,String k,{int lines=1,bool required=false})=>TextFormField(controller:_controller(k),maxLines:lines,decoration:InputDecoration(labelText:'$l${required?' *':''}'),validator:required?(v)=>v==null||v.trim().isEmpty?'$l is required':null:null,onChanged:(v)=>values[k]=v);
  Widget _drop(String l,String k,List<String> opts)=>DropdownButtonFormField<String>(key:ValueKey('$k-${values[k]}'),initialValue:values[k]?.toString(),isExpanded:true,decoration:InputDecoration(labelText:l),items:opts.map((v)=>DropdownMenuItem(value:v,child:Text(v.replaceAll('_',' ')))).toList(),onChanged:(v)=>values[k]=v);
  Future<void> submit()async{
    if(!(formKey.currentState?.validate()??false))return;
    setState(()=>saving=true);
    try{
      final now=DateTime.now();
      String two(int value)=>value.toString().padLeft(2,'0');
      String apiChoice(Object? value)=>'${value??''}'.split('_').where((word)=>word.isNotEmpty).map((word)=>'${word[0].toUpperCase()}${word.substring(1).toLowerCase()}').join(' ');
      final payload=Map<String,dynamic>.from(values);
      // Date and time are required by the API but are captured automatically
      // in this mobile workflow rather than shown as editable fields.
      payload['date']='${now.year}-${two(now.month)}-${two(now.day)}';
      payload['time']='${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
      payload['severity']=apiChoice(values['severity']);
      payload['likelihood']=apiChoice(values['likelihood']);
      await widget.service.create(payload);
      widget.onDone();
    }on ApiException catch(e){_msg(e.message);}finally{if(mounted)setState(()=>saving=false);}
  }
}

class _SafetyWide extends StatelessWidget {
  const _SafetyWide(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

class _SafetyTab extends StatelessWidget {
  const _SafetyTab(this.text, this.active, this.tap);
  final String text;
  final bool active;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: tap,
      child: Container(
          margin: const EdgeInsets.only(right: 24),
          padding: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
              border: active
                  ? const Border(
                      bottom:
                          BorderSide(color: Color(0xFF2563EB), width: 2))
                  : null),
          child: Text(text,
              style: TextStyle(
                  fontSize: 11,
                  color: active ? const Color(0xFF2563EB) : null))));
}
BoxDecoration _box()=>BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFE2E8F0)),borderRadius:BorderRadius.circular(7));

/// Draws a red semi-transparent ellipse at the bottom of the image
/// representing the danger zone, matching the web app YOLOv8 output.
class _DangerZonePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = Colors.red.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.88),
      width: size.width * 0.55,
      height: size.height * 0.18,
    );
    canvas.drawOval(rect, paint);
    canvas.drawOval(rect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Draws label chips (e.g. "person 0.95") for each detection on the image.
/// Positions are relative if bbox is provided, otherwise stacked top-left.
class _DetectionLabelPainter extends CustomPainter {
  const _DetectionLabelPainter(this.detections);
  final List<Map<String, dynamic>> detections;

  @override
  void paint(Canvas canvas, Size size) {
    const textStyle = TextStyle(
        color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700);
    var offsetY = 10.0;
    for (final d in detections) {
      final label = '${d['label'] ?? d['class'] ?? ''}';
      if (label.isEmpty) continue;
      final conf = d['confidence'];
      final confStr = conf is num
          ? ' ${(conf <= 1 ? conf * 100 : conf).toStringAsFixed(0) == '100' ? '1.00' : (conf <= 1 ? conf : conf / 100).toStringAsFixed(2)}'
          : '';
      final text = '$label$confStr';

      // Use bbox if available to position the label
      double lx = 8, ly = offsetY;
      final bbox = d['bbox'] ?? d['box'];
      if (bbox is List && bbox.length >= 2) {
        lx = (bbox[0] is num ? (bbox[0] as num).toDouble() : 8) * size.width;
        ly = (bbox[1] is num ? (bbox[1] as num).toDouble() : offsetY / size.height) * size.height - 18;
        ly = ly.clamp(4, size.height - 20);
      }

      final bgPaint = Paint()..color = Colors.red.withValues(alpha: 0.82);
      final tp = TextPainter(
          text: TextSpan(text: text, style: textStyle),
          textDirection: TextDirection.ltr)
        ..layout();
      final bgRect = Rect.fromLTWH(lx, ly, tp.width + 8, tp.height + 4);
      canvas.drawRect(bgRect, bgPaint);
      tp.paint(canvas, Offset(lx + 4, ly + 2));
      offsetY += 26;
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionLabelPainter old) =>
      old.detections != detections;
}

/// Red warning banner shown top-right of the annotated image.
class _DangerBanner extends StatelessWidget {
  const _DangerBanner(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
          color: const Color(0xFFCC0000),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white, width: 1.5)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.warning_rounded, color: Colors.white, size: 16),
        const SizedBox(width: 6),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('DANGER',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5)),
          Text(message,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5)),
        ]),
      ]));
}
