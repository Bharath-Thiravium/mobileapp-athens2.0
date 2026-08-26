import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class InspectionScreen extends StatefulWidget {
  const InspectionScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<InspectionScreen> createState() => _InspectionScreenState();
}

class _InspectionScreenState extends State<InspectionScreen> {
  static const _draftStorageKey = 'athens_inspection_drafts_v1';
  static const _storage = FlutterSecureStorage();
  static const categories = ['Electrical', 'Civil', 'Quality', 'EHS Inspection'];
  static const forms = [
    _InspectionForm('List of First Aid Box', 'FM-EHS-02', 'Monthly', 5),
    _InspectionForm('List of Fire Extinguishers', 'FM-EHS-03', 'Monthly', 9),
    _InspectionForm('Fire Extinguisher Checklist', 'FM-EHS-04', 'Monthly', 1),
    _InspectionForm('Noise Monitoring Record', 'FM-EHS-08', 'As Required', 5),
    _InspectionForm('Safety Checks for JCB and Dozers', 'FM-EHS-09', 'Monthly', 15),
    _InspectionForm('Safety Induction Form', 'FM-EHS-10', 'As Required', 12),
  ];

  String? category;
  _InspectionForm? selectedForm;
  _InspectionForm? openForm;
  final drafts = <_InspectionDraft>[];

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  Future<void> _loadDrafts() async {
    try {
      final raw = await _storage.read(key: _draftStorageKey);
      if (raw == null || raw.isEmpty) return;
      final saved = (jsonDecode(raw) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map((item) => _InspectionDraft.fromJson(item, forms))
          .whereType<_InspectionDraft>()
          .toList();
      if (mounted) setState(() => drafts.addAll(saved));
    } catch (_) {
      // A corrupt or older draft must not stop the inspection dashboard loading.
    }
  }

  Future<void> _persistDrafts() => _storage.write(
        key: _draftStorageKey,
        value: jsonEncode(drafts.map((draft) => draft.toJson()).toList()),
      );

  void _saveDraft(_InspectionDraft draft) {
    setState(() {
      drafts.removeWhere((item) => item.form.code == draft.form.code);
      drafts.add(draft);
    });
    _persistDrafts();
  }

  @override
  Widget build(BuildContext context) => openForm == null ? _dashboard() : _form();

  Widget _dashboard() => ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
          const Text('Inspection Dashboard',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          const Spacer(),
          OutlinedButton.icon(
              onPressed: _help,
              icon: const Icon(Icons.help_outline, size: 16),
              label: const Text('Help')),
          const SizedBox(width: 10),
          SizedBox(width: 190, child: _categoryPicker()),
          const SizedBox(width: 10),
          SizedBox(width: 210, child: _formPicker()),
        ]),
        const SizedBox(height: 4),
        const Text('Monitor inspection activities, compliance rates, and performance metrics',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 22),
        LayoutBuilder(builder: (_, size) {
          final width = size.maxWidth > 850 ? (size.maxWidth - 36) / 4 : (size.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _metric('Total Inspections', '156', Icons.assignment_outlined, width),
            _metric('Completed', '142', Icons.check_circle_outline, width, color: Colors.green),
            _metric('Compliance Rate', '94.2%', Icons.bar_chart_outlined, width, color: Colors.green),
            _metric('Critical Findings', '3', Icons.warning_amber_outlined, width, color: Colors.orange),
          ]);
        }),
        const SizedBox(height: 18),
        _drafts(),
        const SizedBox(height: 20),
        Row(children: [const Icon(Icons.description_outlined, color: Color(0xFF06B6D4)), const SizedBox(width: 7), const Text('Available Inspection Forms', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(width: 8), Text('${forms.length} forms available', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))]),
        const Divider(),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 14, children: forms.map(_formCard).toList()),
      ]);

  Widget _categoryPicker() => DropdownButtonFormField<String>(
      initialValue: category,
      hint: const Text('Inspection Category'),
      isExpanded: true,
      items: categories.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
      onChanged: (value) => setState(() {
        category = value;
        selectedForm = null;
      }));

  Widget _formPicker() => DropdownButtonFormField<_InspectionForm>(
      initialValue: selectedForm,
      hint: const Text('Select Inspection Form'),
      isExpanded: true,
      items: forms.map((form) => DropdownMenuItem(value: form, child: Text(form.name, overflow: TextOverflow.ellipsis))).toList(),
      onChanged: (value) => setState(() => selectedForm = value));

  Widget _metric(String label, String value, IconData icon, double width, {Color color = const Color(0xFF2563EB)}) => Container(width: width, height: 92, padding: const EdgeInsets.all(16), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))), const Spacer(), Row(children: [Icon(icon, color: color), const SizedBox(width: 6), Text(value, style: TextStyle(fontSize: 20, color: color, fontWeight: FontWeight.w700))]) ]));

  Widget _drafts() => Container(padding: const EdgeInsets.all(16), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('My Draft Inspections', style: TextStyle(fontWeight: FontWeight.w800)), const Divider(), if (drafts.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('No draft inspections found.'))) else ...drafts.map((draft) => ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.description_outlined, color: Color(0xFF1677FF)), title: Text(draft.form.name), subtitle: Text('${draft.form.code} • Saved ${draft.savedAt}'), trailing: OutlinedButton(onPressed: () => setState(() => openForm = draft.form), child: const Text('Open'))))]));

  Widget _formCard(_InspectionForm form) => SizedBox(width: 260, child: Container(padding: const EdgeInsets.all(14), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Icon(Icons.description_outlined, color: Color(0xFF06B6D4)), const SizedBox(width: 8), Expanded(child: Text(form.name, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis))]), const SizedBox(height: 12), Text('${form.items} items  •  ${form.frequency}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))), const SizedBox(height: 6), Text('Document: ${form.code}', style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))), const SizedBox(height: 12), SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => setState(() => openForm = form), icon: const Icon(Icons.chevron_right, size: 16), label: const Text('Open Form')))])));

  Widget _form() {
    _InspectionDraft? savedDraft;
    for (final draft in drafts) {
      if (draft.form.code == openForm!.code) {
        savedDraft = draft;
        break;
      }
    }
    return _InspectionEntry(
      form: openForm!,
      initialDraft: savedDraft,
      onBack: () => setState(() => openForm = null),
      onSaved: _saveDraft,
    );
  }

  void _help() => showDialog<void>(context: context, builder: (context) => AlertDialog(title: const Text('Inspection Help'), content: const Text('Choose an inspection category and form, then select Open Form. Complete required details, add checklist rows where needed, and save a draft or submit when the inspection is ready.'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]));
}

class _InspectionEntry extends StatefulWidget {
  const _InspectionEntry({required this.form, required this.onBack, required this.onSaved, this.initialDraft});
  final _InspectionForm form;
  final _InspectionDraft? initialDraft;
  final VoidCallback onBack;
  final ValueChanged<_InspectionDraft> onSaved;

  @override
  State<_InspectionEntry> createState() => _InspectionEntryState();
}

class _InspectionEntryState extends State<_InspectionEntry> {
  final key = GlobalKey<FormState>();
  final rows = <_CheckRow>[];
  final fields = <String, TextEditingController>{for (final name in ['project', 'date', 'location', 'inspector', 'reference', 'remarks', 'action', 'custodian', 'area', 'instrument', 'calibration', 'operator', 'equipment', 'operatorLicense', 'inductionDate', 'inducteeName', 'company', 'designation', 'idNumber', 'mobile', 'signature']) name: TextEditingController()};
  bool submitting = false;
  bool get _isFirstAidBox => widget.form.code == 'FM-EHS-02';
  bool get _isFireExtinguisher => widget.form.code == 'FM-EHS-03';
  bool get _isFireChecklist => widget.form.code == 'FM-EHS-04';
  bool get _isNoiseRecord => widget.form.code == 'FM-EHS-08';
  bool get _isJcbCheck => widget.form.code == 'FM-EHS-09';
  bool get _isInduction => widget.form.code == 'FM-EHS-10';
  bool get _isExtendedEhs => _isFireChecklist || _isNoiseRecord || _isJcbCheck || _isInduction;

  @override
  void initState() {
    super.initState();
    final savedDraft = widget.initialDraft;
    if (savedDraft != null) {
      for (final entry in savedDraft.fieldValues.entries) {
        fields[entry.key]?.text = entry.value;
      }
      rows.addAll(savedDraft.rows.map(_CheckRow.fromJson));
    } else {
      rows.addAll(List.generate(widget.form.items, (_) => _CheckRow()));
      if (_isInduction) {
        const topics = ['Site rules and emergency procedures', 'PPE requirement', 'Work at height and lifting safety', 'Incident reporting and first aid', 'Environmental and housekeeping requirements'];
        for (var i = 0; i < rows.length && i < topics.length; i++) { rows[i].item.text = topics[i]; }
      }
      if (_isJcbCheck) {
        const checks = ['Ensure horn and warning lights are working', 'Tyres / tracks are in good condition', 'Hydraulic systems have no leakage', 'Seat belt is available and used', 'Operator has valid authorization'];
        for (var i = 0; i < rows.length && i < checks.length; i++) { rows[i].item.text = checks[i]; }
      }
    }
  }

  @override
  void dispose() { for (final controller in fields.values) { controller.dispose(); } for (final row in rows) { row.dispose(); } super.dispose(); }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          const Expanded(child: SizedBox()),
          OutlinedButton.icon(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _print, icon: const Icon(Icons.print, size: 16), label: const Text('Print / Export PDF')),
        ]),
        const SizedBox(height: 8),
        Text(widget.form.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        Text('${widget.form.code} | ${widget.form.frequency}', style: const TextStyle(color: Color(0xFF64748B))),
        const SizedBox(height: 18),
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: Container(padding: const EdgeInsets.all(22), decoration: _box(), child: Form(key: key, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _isFirstAidBox ? _firstAidHeader() : _isFireExtinguisher ? _registerHeader() : _isExtendedEhs ? _ehsHeader() : Center(child: Column(children: [const Text('ATHENA SOLUTIONS', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))), const SizedBox(height: 8), Text(widget.form.name.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800))])),
          const Divider(height: 20),
          _section(_isFirstAidBox ? 'First Aid Box Details' : _isFireExtinguisher ? 'Register Details' : _isExtendedEhs ? _extendedDetailsTitle : 'Inspection Details', _isFirstAidBox ? [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Inspection Date', required: true)), const SizedBox(height: 8), _pair(_input('reference', 'First Aid Box No.', required: true), _input('location', 'Location', required: true)), const SizedBox(height: 8), SizedBox(width: 360, child: _input('custodian', 'Custodian'))] : _isFireExtinguisher ? [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Register Date', required: true)), const SizedBox(height: 8), _pair(_input('inspector', 'Maintained By', required: true), _input('location', 'Department / Area'))] : _isExtendedEhs ? _extendedDetails() : [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Inspection Date', required: true)), const SizedBox(height: 12), _pair(_input('reference', 'Reference / Asset No.'), _input('location', 'Location', required: true)), const SizedBox(height: 12), _pair(_input('inspector', 'Inspected By', required: true), _input('remarks', 'General Remarks'))]),
          _section(_isFirstAidBox ? 'First Aid Box Contents' : _isFireExtinguisher ? 'Fire Extinguisher Register' : _isExtendedEhs ? _extendedChecklistTitle : '${widget.form.name} Checklist', [_isFireExtinguisher ? _fireTable() : _isFireChecklist ? _fireChecklistTable() : _isExtendedEhs ? _extendedTable() : _checkTable(), Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => rows.add(_CheckRow())), icon: const Icon(Icons.add, size: 16), label: const Text('Add Row')))]),
          if (_isNoiseRecord) _section('Control Measures', [_pair(_input('action', 'Control Actions Required', lines: 2), _input('reference', 'Next Monitoring Date'))]),
          if (_isFireChecklist || _isInduction) _section(_isInduction ? 'Declaration' : 'Closeout', [_pair(_input('action', _isInduction ? 'Inductee confirms instructions are understood' : 'Action Required', lines: 2), _input('signature', _isInduction ? 'Trainer / Safety Officer Name' : 'Inspector Signature', lines: 2))]),
          if (_isJcbCheck) _section('Follow-up', [_input('action', 'Action Required / Corrective Actions', lines: 2)]),
          if (!_isFirstAidBox && !_isFireExtinguisher && !_isExtendedEhs) _section('Closeout', [_input('action', 'Action Required / Corrective Actions', lines: 3)]),
          if (_isFirstAidBox) const Padding(padding: EdgeInsets.only(top: 14), child: Row(children: [Expanded(child: Divider()), Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Controlled Document   |   ATHENA SOLUTIONS   |   FM-EHS-02', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600))), Expanded(child: Divider())])),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [OutlinedButton(onPressed: submitting ? null : () => _save(true), child: const Text('Save Draft')), const SizedBox(width: 8), FilledButton(onPressed: submitting ? null : () => _save(false), child: Text(submitting ? 'Saving...' : 'Submit Inspection'))])
        ]))))),
      ]);

  Widget _section(String title, List<Widget> children) => Container(margin: const EdgeInsets.only(top: 16), padding: const EdgeInsets.all(14), color: const Color(0xFFF8FAFC), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)), const Divider(), ...children]));
  Widget _firstAidHeader() => Column(children: [
    Row(children: [
      Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _documentLogo())),
      const Expanded(flex: 4, child: Column(children: [Text('ATHENA SOLUTIONS', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))), SizedBox(height: 4), Text('LIST OF FIRST AID BOX', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))])),
      Expanded(flex: 2, child: Table(border: TableBorder.all(color: const Color(0xFF111827)), children: const [TableRow(children: [Padding(padding: EdgeInsets.all(3), child: Text('Document No.', style: TextStyle(fontSize: 8))), Padding(padding: EdgeInsets.all(3), child: Text('FM-EHS-02', style: TextStyle(fontSize: 8)))]), TableRow(children: [Padding(padding: EdgeInsets.all(3), child: Text('Revision No.', style: TextStyle(fontSize: 8))), Padding(padding: EdgeInsets.all(3), child: Text('0', style: TextStyle(fontSize: 8)))]), TableRow(children: [Padding(padding: EdgeInsets.all(3), child: Text('Page No.', style: TextStyle(fontSize: 8))), Padding(padding: EdgeInsets.all(3), child: Text('1 of 1', style: TextStyle(fontSize: 8)))])]))
    ]),
    const SizedBox(height: 12),
    Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 7), decoration: BoxDecoration(border: Border.all(color: const Color(0xFF111827))), child: const Center(child: Text('LIST OF FIRST AID BOX  |  Monthly', style: TextStyle(fontWeight: FontWeight.w800))))
  ]);
  Widget _documentLogo() => SizedBox(
      width: 42,
      height: 42,
      child: Image.network('/assets/athens_logo.jpeg',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(Icons.account_balance_outlined,
              color: Color(0xFF0F2A55))));
  Widget _registerHeader() => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFF0F2A55))),
      child: Row(children: [
        SizedBox(width: 66, child: _documentLogo()),
        const VerticalDivider(),
        const Expanded(child: Column(children: [
          Text('LIST OF FIRE EXTINGUISHERS', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))),
          SizedBox(height: 5),
          Text('Fire extinguisher register and monthly/as-required inspection list', style: TextStyle(fontSize: 11, color: Color(0xFF64748B)))
        ])),
        Container(width: 110, padding: const EdgeInsets.only(left: 10), decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0xFF0F2A55)))), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Document No.', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700)), Text('FM-EHS-03', style: TextStyle(fontSize: 10)), SizedBox(height: 5), Text('Revision: 0', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700))]))
      ]));
  Widget _ehsHeader() => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFF0F2A55))),
      child: Row(children: [
        SizedBox(width: 58, child: _documentLogo()),
        const VerticalDivider(),
        Expanded(child: Column(children: [
          Text(widget.form.name.toUpperCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))),
          const SizedBox(height: 4),
          Text(_headerSubtitle, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        ])),
        Container(width: 100, padding: const EdgeInsets.only(left: 9), decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0xFF0F2A55)))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Document No.', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700)), Text(widget.form.code, style: const TextStyle(fontSize: 9)), const SizedBox(height: 4), const Text('Revision: 0', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700))]))
      ]));
  String get _headerSubtitle => _isFireChecklist ? 'FM-EHS-04 fire extinguisher condition checklist.' : _isNoiseRecord ? 'Noise monitoring record for daytime and nighttime readings.' : _isJcbCheck ? 'FM-EHS-09 safety checks for JCB and Dozers.' : 'EHS safety induction record for workers, visitors, and contractors.';
  String get _extendedDetailsTitle => _isNoiseRecord ? 'Monitoring Details' : _isJcbCheck ? 'Equipment Details' : _isInduction ? 'Induction Details' : 'Inspection Details';
  String get _extendedChecklistTitle => _isNoiseRecord ? 'Noise Readings' : _isJcbCheck ? 'Safety Check List' : _isInduction ? 'Induction Topics' : 'Fire Extinguisher Condition Checklist';
  List<Widget> _extendedDetails() {
    if (_isNoiseRecord) return [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Monitoring Date', required: true)), const SizedBox(height: 8), _pair(_input('instrument', 'Instrument No.', required: true), _input('calibration', 'Calibration Due Date')), const SizedBox(height: 8), SizedBox(width: 390, child: _input('inspector', 'Monitored By', required: true))];
    if (_isJcbCheck) return [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Inspection Date', required: true)), const SizedBox(height: 8), _pair(_input('equipment', 'Equipment Type', required: true), _input('reference', 'Equipment No.', required: true)), const SizedBox(height: 8), _pair(_input('operator', 'Operator Name', required: true), _input('operatorLicense', 'Operator License No.')), const SizedBox(height: 8), SizedBox(width: 390, child: _input('location', 'Work Location', required: true))];
    if (_isInduction) return [_pair(_input('inductionDate', 'Induction Date', required: true), _input('inducteeName', 'Inductee Name', required: true)), const SizedBox(height: 8), _pair(_input('company', 'Company / Contractor'), _input('designation', 'Designation / Trade')), const SizedBox(height: 8), _pair(_input('idNumber', 'ID / Passport No.'), _input('mobile', 'Mobile No.'))];
    return [_pair(_input('project', 'Project / Site', required: true), _input('date', 'Inspection Date', required: true)), const SizedBox(height: 8), _pair(_input('inspector', 'Inspected By', required: true), _input('area', 'Area / Location', required: true))];
  }
  Widget _fireChecklistTable() {
    const headers = ['S.No', 'Location', 'Extinguisher No.', 'Type', 'Pressure OK', 'Pin / Seal OK', 'Hose / Nozzle OK', 'Access Clear', 'Remarks'];
    Widget cell(Widget child) => Padding(padding: const EdgeInsets.all(3), child: child);
    Widget input(TextEditingController controller, String hint) => SizedBox(height: 30, child: TextField(controller: controller, decoration: InputDecoration(isDense: true, hintText: hint)));
    Widget choice(String? value, ValueChanged<String?> changed) => SizedBox(height: 30, child: DropdownButtonFormField<String>(initialValue: value, isDense: true, decoration: const InputDecoration(isDense: true), items: const [DropdownMenuItem(value: 'good', child: Text('Good')), DropdownMenuItem(value: 'not_ok', child: Text('Not OK')), DropdownMenuItem(value: 'na', child: Text('N/A'))], onChanged: changed));
    return Table(
        border: TableBorder.all(color: const Color(0xFFE2E8F0)),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(decoration: const BoxDecoration(color: Color(0xFFF8FAFC)), children: headers.map((header) => cell(Text(header, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700)))).toList()),
          for (var index = 0; index < rows.length; index++)
            TableRow(children: [
              cell(Text('${index + 1}', style: const TextStyle(fontSize: 10))),
              cell(input(rows[index].location, 'Location')),
              cell(input(rows[index].assetNo, 'Extinguisher No.')),
              cell(choice(rows[index].type, (value) => setState(() => rows[index].type = value))),
              cell(choice(rows[index].pressure, (value) => setState(() => rows[index].pressure = value))),
              cell(choice(rows[index].pinSeal, (value) => setState(() => rows[index].pinSeal = value))),
              cell(choice(rows[index].hose, (value) => setState(() => rows[index].hose = value))),
              cell(choice(rows[index].accessClear, (value) => setState(() => rows[index].accessClear = value))),
              cell(input(rows[index].remarks, 'Remarks')),
            ])
        ]);
  }
  Widget _extendedTable() {
    final headers = _isNoiseRecord ? const ['S.No', 'Monitoring Location', 'Time', 'Day dB(A)', 'Night dB(A)', 'Limit dB(A)', 'Compliance', 'Remarks'] : _isJcbCheck ? const ['S.No', 'Safety Check Point', 'Status', 'Corrective Action', 'Responsible', 'Target Date'] : _isInduction ? const ['S.No', 'Topic Covered', 'Covered', 'Remarks'] : const ['S.No', 'Location', 'Extinguisher No.', 'Type', 'Pressure OK', 'Pin / Seal OK', 'Hose / Nozzle OK', 'Access Clear', 'Remarks'];
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(columns: headers.map((header) => DataColumn(label: Text(header))).toList(), rows: List.generate(rows.length, (index) {
      final row = rows[index];
      Widget text(TextEditingController controller, String hint, [double width = 105]) => SizedBox(width: width, child: TextField(controller: controller, decoration: InputDecoration(isDense: true, hintText: hint)));
      Widget status([String hint = 'Status']) => SizedBox(width: 92, child: DropdownButtonFormField<String>(initialValue: row.condition, isDense: true, items: const [DropdownMenuItem(value: 'good', child: Text('Good')), DropdownMenuItem(value: 'attention', child: Text('Attention')), DropdownMenuItem(value: 'poor', child: Text('Poor'))], onChanged: (value) => setState(() => row.condition = value ?? 'good')));
      if (_isNoiseRecord) return DataRow(cells: [DataCell(Text('${index + 1}')), DataCell(text(row.location, 'Location')), DataCell(text(row.time, 'Time', 80)), DataCell(text(row.dayValue, 'dB(A)', 78)), DataCell(text(row.nightValue, 'dB(A)', 78)), DataCell(text(row.limit, 'dB(A)', 78)), DataCell(status('Compliance')), DataCell(text(row.remarks, 'Remarks'))]);
      if (_isJcbCheck) return DataRow(cells: [DataCell(Text('${index + 1}')), DataCell(text(row.item, 'Safety check point', 190)), DataCell(status()), DataCell(text(row.action, 'Action')), DataCell(text(row.responsible, 'Responsible')), DataCell(text(row.targetDate, 'dd-mm-yyyy'))]);
      if (_isInduction) return DataRow(cells: [DataCell(Text('${index + 1}')), DataCell(text(row.item, 'Topic covered', 190)), DataCell(status('Covered')), DataCell(text(row.remarks, 'Remarks', 180))]);
      return DataRow(cells: [DataCell(Text('${index + 1}')), DataCell(text(row.location, 'Location')), DataCell(text(row.assetNo, 'Extinguisher No.')), DataCell(status('Type')), DataCell(status('Pressure')), DataCell(status('Pin / Seal')), DataCell(status('Hose')), DataCell(status('Access')), DataCell(text(row.remarks, 'Remarks'))]);
    })));
  }
  Widget _input(String keyName, String label, {bool required = false, int lines = 1}) => TextFormField(controller: fields[keyName], maxLines: lines, validator: required ? (value) => value == null || value.trim().isEmpty ? '$label is required' : null : null, decoration: InputDecoration(labelText: '$label${required ? ' *' : ''}'));
  Widget _pair(Widget first, Widget second) => LayoutBuilder(builder: (_, size) => size.maxWidth < 600 ? Column(children: [first, const SizedBox(height: 12), second]) : Row(children: [Expanded(child: first), const SizedBox(width: 12), Expanded(child: second)]));

  Widget _checkTable() => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
          columns: [
            const DataColumn(label: Text('S.No')),
            const DataColumn(label: Text('Item / Location')),
            const DataColumn(label: Text('Required Qty')),
            const DataColumn(label: Text('Available Qty')),
            if (_isFirstAidBox) const DataColumn(label: Text('Expiry Date')),
            const DataColumn(label: Text('Condition')),
            const DataColumn(label: Text('Remarks')),
            const DataColumn(label: Text('')),
          ],
          rows: List.generate(rows.length, (index) {
            final row = rows[index];
            return DataRow(cells: [
              DataCell(Text('${index + 1}')),
              DataCell(SizedBox(width: 150, child: TextField(controller: row.item, decoration: const InputDecoration(isDense: true, hintText: 'Item')))),
              DataCell(SizedBox(width: 78, child: TextField(controller: row.required, decoration: const InputDecoration(isDense: true)))),
              DataCell(SizedBox(width: 78, child: TextField(controller: row.available, decoration: const InputDecoration(isDense: true)))),
              if (_isFirstAidBox) DataCell(SizedBox(width: 105, child: TextField(controller: row.expiry, decoration: const InputDecoration(isDense: true, hintText: 'dd-mm-yyyy')))),
              DataCell(SizedBox(width: 115, child: DropdownButtonFormField<String>(initialValue: row.condition, isDense: true, isExpanded: true, items: const [DropdownMenuItem(value: 'good', child: Text('Good')), DropdownMenuItem(value: 'attention', child: Text('Needs attention')), DropdownMenuItem(value: 'poor', child: Text('Poor'))], onChanged: (value) => setState(() => row.condition = value ?? 'good')))),
              DataCell(SizedBox(width: 120, child: TextField(controller: row.remarks, decoration: const InputDecoration(isDense: true)))),
              DataCell(IconButton(onPressed: rows.length == 1 ? null : () => setState(() { final removed = rows.removeAt(index); removed.dispose(); }), tooltip: 'Remove row', icon: const Icon(Icons.delete_outline, size: 18))),
            ]);
          })));

  Widget _fireTable() => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
          columns: const [
            DataColumn(label: Text('S.No')),
            DataColumn(label: Text('Asset / FE No.')),
            DataColumn(label: Text('Location')),
            DataColumn(label: Text('Capacity')),
            DataColumn(label: Text('Type')),
            DataColumn(label: Text('Installation Date')),
            DataColumn(label: Text('Expiry / Refill Due')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Remarks')),
          ],
          rows: List.generate(rows.length, (index) {
            final row = rows[index];
            Widget text(TextEditingController controller, String hint, double width) => SizedBox(width: width, child: TextField(controller: controller, decoration: InputDecoration(isDense: true, hintText: hint)));
            return DataRow(cells: [
              DataCell(Text('${index + 1}')),
              DataCell(text(row.assetNo, 'Asset / FE No.', 115)),
              DataCell(text(row.location, 'Location', 105)),
              DataCell(text(row.capacity, 'Capacity', 90)),
              DataCell(SizedBox(width: 105, child: DropdownButtonFormField<String>(initialValue: row.type, isDense: true, hint: const Text('Type'), items: const [DropdownMenuItem(value: 'abc', child: Text('ABC')), DropdownMenuItem(value: 'co2', child: Text('CO₂')), DropdownMenuItem(value: 'foam', child: Text('Foam'))], onChanged: (value) => setState(() => row.type = value)))),
              DataCell(text(row.installationDate, 'dd-mm-yyyy', 120)),
              DataCell(text(row.expiry, 'dd-mm-yyyy', 120)),
              DataCell(SizedBox(width: 105, child: DropdownButtonFormField<String>(initialValue: row.status, isDense: true, hint: const Text('Status'), items: const [DropdownMenuItem(value: 'serviceable', child: Text('Serviceable')), DropdownMenuItem(value: 'due', child: Text('Due')), DropdownMenuItem(value: 'unserviceable', child: Text('Unserviceable'))], onChanged: (value) => setState(() => row.status = value)))),
              DataCell(text(row.remarks, 'Remarks', 110)),
            ]);
          })));

  Future<void> _save(bool draft) async {
    if (!draft && !(key.currentState?.validate() ?? false)) return;
    setState(() => submitting = true);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => submitting = false);
    widget.onSaved(_InspectionDraft(
      widget.form,
      DateTime.now(),
      fieldValues: {for (final entry in fields.entries) entry.key: entry.value.text},
      rows: rows.map((row) => row.toJson()).toList(),
    ));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(draft ? 'Inspection draft saved permanently.' : 'Inspection submitted locally.')));
    if (!draft) widget.onBack();
  }
  void _print() => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Print / PDF export will be available when the Inspection document service is connected.')));
}

class _CheckRow {
  _CheckRow();

  final item = TextEditingController(); final required = TextEditingController(text: '1'); final available = TextEditingController(); final expiry = TextEditingController(); final remarks = TextEditingController(); final assetNo = TextEditingController(); final location = TextEditingController(); final capacity = TextEditingController(); final installationDate = TextEditingController(); final time = TextEditingController(); final dayValue = TextEditingController(); final nightValue = TextEditingController(); final limit = TextEditingController(); final action = TextEditingController(); final responsible = TextEditingController(); final targetDate = TextEditingController(); String condition = 'good'; String? type; String? status; String? pressure; String? pinSeal; String? hose; String? accessClear;
  void dispose() { item.dispose(); required.dispose(); available.dispose(); expiry.dispose(); remarks.dispose(); assetNo.dispose(); location.dispose(); capacity.dispose(); installationDate.dispose(); time.dispose(); dayValue.dispose(); nightValue.dispose(); limit.dispose(); action.dispose(); responsible.dispose(); targetDate.dispose(); }
  static String _value(Map<String, dynamic> data, String key) => data[key]?.toString() ?? '';
  factory _CheckRow.fromJson(Map<String, dynamic> data) {
    final row = _CheckRow();
    row.item.text = _value(data, 'item'); row.required.text = _value(data, 'required'); row.available.text = _value(data, 'available'); row.expiry.text = _value(data, 'expiry'); row.remarks.text = _value(data, 'remarks'); row.assetNo.text = _value(data, 'assetNo'); row.location.text = _value(data, 'location'); row.capacity.text = _value(data, 'capacity'); row.installationDate.text = _value(data, 'installationDate'); row.time.text = _value(data, 'time'); row.dayValue.text = _value(data, 'dayValue'); row.nightValue.text = _value(data, 'nightValue'); row.limit.text = _value(data, 'limit'); row.action.text = _value(data, 'action'); row.responsible.text = _value(data, 'responsible'); row.targetDate.text = _value(data, 'targetDate');
    row.condition = _value(data, 'condition').isEmpty ? 'good' : _value(data, 'condition'); row.type = data['type']?.toString(); row.status = data['status']?.toString(); row.pressure = data['pressure']?.toString(); row.pinSeal = data['pinSeal']?.toString(); row.hose = data['hose']?.toString(); row.accessClear = data['accessClear']?.toString();
    return row;
  }
  Map<String, dynamic> toJson() => {'item': item.text, 'required': required.text, 'available': available.text, 'expiry': expiry.text, 'remarks': remarks.text, 'assetNo': assetNo.text, 'location': location.text, 'capacity': capacity.text, 'installationDate': installationDate.text, 'time': time.text, 'dayValue': dayValue.text, 'nightValue': nightValue.text, 'limit': limit.text, 'action': action.text, 'responsible': responsible.text, 'targetDate': targetDate.text, 'condition': condition, 'type': type, 'status': status, 'pressure': pressure, 'pinSeal': pinSeal, 'hose': hose, 'accessClear': accessClear};
}
class _InspectionForm { const _InspectionForm(this.name, this.code, this.frequency, this.items); final String name, code, frequency; final int items; }
class _InspectionDraft {
  const _InspectionDraft(this.form, this.savedAt, {required this.fieldValues, required this.rows});
  final _InspectionForm form;
  final DateTime savedAt;
  final Map<String, String> fieldValues;
  final List<Map<String, dynamic>> rows;

  factory _InspectionDraft.fromJson(Map<String, dynamic> data, List<_InspectionForm> forms) {
    final form = forms.where((item) => item.code == data['formCode']).toList();
    if (form.isEmpty) throw const FormatException('Unknown inspection form');
    final rawFields = (data['fieldValues'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final rawRows = (data['rows'] as List? ?? const <dynamic>[])
        .whereType<Map>()
        .map((row) => row.cast<String, dynamic>())
        .toList();
    return _InspectionDraft(form.first, DateTime.tryParse(data['savedAt']?.toString() ?? '') ?? DateTime.now(), fieldValues: rawFields.map((key, value) => MapEntry(key, value?.toString() ?? '')), rows: rawRows);
  }

  Map<String, dynamic> toJson() => {'formCode': form.code, 'savedAt': savedAt.toIso8601String(), 'fieldValues': fieldValues, 'rows': rows};
}
BoxDecoration _box() => BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(8));
