import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/quality_service.dart';

class QualityScreen extends StatefulWidget {
  const QualityScreen({super.key});
  @override
  State<QualityScreen> createState() => _QualityScreenState();
}

class _QualityScreenState extends State<QualityScreen> {
  late final QualityService service;
  List<Map<String, dynamic>> findings = const [],
      fixings = const [],
      logs = const [],
      defects = const [];
  Map<String, dynamic> stats = const {};
  int section = 0;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    service = QualityService(context.read<AuthProvider>().api);
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final r = await Future.wait([
        service.findings(),
        service.fixings(),
        service.logs(),
        service.stats(),
        service.defects()
      ]);
      findings = r[0] as List<Map<String, dynamic>>;
      fixings = r[1] as List<Map<String, dynamic>>;
      logs = r[2] as List<Map<String, dynamic>>;
      stats = r[3] as Map<String, dynamic>;
      defects = r[4] as List<Map<String, dynamic>>;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 22, 18, 30), children: [
        const Text('Quality Management',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))),
        const SizedBox(height: 4),
        const Text(
            'Quality findings, fixings, NCR, CAPA, root cause analysis, audit logs and analytics.',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        const SizedBox(height: 16),
        Wrap(spacing: 22, children: [
          _tab('Findings & Fixings', Icons.verified_outlined, 0),
          _tab('Defect Management', Icons.bug_report_outlined, 1),
          _tab('Root Cause Analysis', Icons.account_tree_outlined, 2),
          _tab('Quality Analytics', Icons.bar_chart_outlined, 3)
        ]),
        const Divider(),
        const SizedBox(height: 10),
        if (section == 0)
          _findingsSystem()
        else if (section == 1)
          _simpleList('Quality Defects', defects)
        else if (section == 2)
          _rcaDashboard()
        else
          _analytics()
      ]));
  Widget _tab(String text, IconData icon, int i) => InkWell(
      onTap: () => setState(() => section = i),
      child: Container(
          padding: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
              border: section == i
                  ? const Border(
                      bottom: BorderSide(color: Color(0xFF2563EB), width: 2))
                  : null),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: section == i ? const Color(0xFF2563EB) : const Color(0xFF334155)),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontSize: 11, color: section == i ? const Color(0xFF2563EB) : const Color(0xFF334155))),
          ])));
  Widget _findingsSystem() => Column(children: [
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: _box(),
            child: Row(children: [
              const Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Quality Findings & Fixings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))),
                    Text(
                        'AI-assisted QA/QC workflow for findings, NCR, CAPA, RCA, verification and closure.',
                        style:
                            TextStyle(fontSize: 10, color: Color(0xFF64748B)))
                  ])),
              OutlinedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Voice assistant is not configured for this deployment.'))),
                  icon: const Icon(Icons.mic_none, size: 15),
                  label: const Text('Voice Assistant', style: TextStyle(fontSize: 11))),
              const SizedBox(width: 8),
              FilledButton.icon(
                  onPressed: () => _createDialog(),
                  icon: const Icon(Icons.add, size: 15),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB), textStyle: const TextStyle(fontSize: 11)),
                  label: const Text('New Finding'))
            ])),
        const SizedBox(height: 14),
        Wrap(spacing: 18, runSpacing: 10, children: [
          _sub('Quality Findings', Icons.verified_outlined, 0, findings.length),
          _sub('Quality Fixings', Icons.build_outlined, 1, fixings.length),
          _sub('NCR', Icons.description_outlined, 2,
              findings.where((e) => e['ncr_required'] == true).length),
          _sub('CAPA', Icons.task_alt_outlined, 3, fixings.length),
          _sub('Root Cause Analysis', Icons.account_tree_outlined, 4, 0),
          _sub('Inspection Audit Logs', Icons.article_outlined, 5, logs.length),
          _sub('Quality Analytics Dashboard', Icons.bar_chart_outlined, 6, 0)
        ]),
        const Divider(),
        const SizedBox(height: 10),
        if (loading)
          const Padding(
              padding: EdgeInsets.all(70), child: CircularProgressIndicator())
        else
          _innerContent()
      ]);
  int inner = 0;
  Widget _sub(String t, IconData icon, int i, int count) => InkWell(
      onTap: () => setState(() => inner = i),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: inner == i ? const Color(0xFF2563EB) : const Color(0xFF475569)),
        const SizedBox(width: 4),
        Text('$t${count > 0 ? ' ($count)' : ''}', style: TextStyle(fontSize: 10, color: inner == i ? const Color(0xFF2563EB) : const Color(0xFF334155), fontWeight: inner == i ? FontWeight.w700 : null)),
      ]));
  Widget _innerContent() {
    if (inner == 1) return _fixingTable();
    if (inner == 2) {
      return _table(
          findings.where((e) => e['ncr_required'] == true).toList(), false);
    }
    if (inner == 3) return _fixingTable(capa: true);
    if (inner == 4) return _rcaCards();
    if (inner == 5) return _auditTable();
    if (inner == 6) return _analytics();
    return _table(findings, false);
  }

  Widget _table(List<Map<String, dynamic>> rows, bool fixing) => Container(
      height: 260,
      width: double.infinity,
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 14, 7), child: Row(children: [
          const Expanded(child: Text('Quality Findings', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)))),
          FilledButton.icon(onPressed: _createDialog, icon: const Icon(Icons.add, size: 14), label: const Text('Create Finding'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB), minimumSize: const Size(0, 30), textStyle: const TextStyle(fontSize: 10))),
        ])),
        const Divider(height: 1),
        Expanded(child: rows.isEmpty
          ? const Center(child: Text('No data'))
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                  headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
                  headingRowHeight: 38,
                  dataRowMinHeight: 52,
                  dataRowMaxHeight: 58,
                  horizontalMargin: 16,
                  columnSpacing: 22,
                  headingTextStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)),
                  columns: const [
                    DataColumn(label: Text('Finding ID')),
                    DataColumn(label: Text('Finding Title')),
                    DataColumn(label: Text('Department')),
                    DataColumn(label: Text('Work Area')),
                    DataColumn(label: Text('Fixings')),
                    DataColumn(label: Text('NCR')),
                    DataColumn(label: Text('Severity')),
                    DataColumn(label: Text('Priority')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Actions'))
                  ],
                  rows: rows
                      .map((r) => DataRow(cells: [
                            DataCell(
                                Text('${r['finding_id'] ?? r['id'] ?? ''}')),
                            DataCell(Text(
                                '${r['defect_title'] ?? r['title'] ?? ''}')),
                            DataCell(Text('${r['department'] ?? ''}')),
                            DataCell(Text('${r['inspection_area'] ?? ''}')),
                            DataCell(_countPill('${r['fixings_count'] ?? 0}')),
                            DataCell(_ncrPill('${r['ncr_number'] ?? 'Not Generated'}')),
                            DataCell(_severityPill('${r['severity'] ?? 'medium'}')),
                            DataCell(_plainPill('${r['priority'] ?? 'normal'}')),
                            DataCell(SizedBox(width: 132, height: 30, child: DropdownButtonFormField<String>(
                              initialValue: _findingStatus(r), isDense: true, isExpanded: true,
                              decoration: const InputDecoration(contentPadding: EdgeInsets.only(left: 6, right: 2, top: 5, bottom: 5)),
                              selectedItemBuilder: (_) => const ['Open', 'Under Review', 'Root Cause Analysis', 'Fixing Assigned', 'Corrective Action', 'Verification Pending', 'Closed'].map((s) => Align(alignment: Alignment.centerLeft, child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)))).toList(),
                              items: const ['Open', 'Under Review', 'Root Cause Analysis', 'Fixing Assigned', 'Corrective Action', 'Verification Pending', 'Closed'].map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)))).toList(),
                              onChanged: (value) { if (value != null) setState(() => r['status'] = value.toLowerCase().replaceAll(' ', '_')); },
                            ))),
                            DataCell(Wrap(spacing: 3, runSpacing: 2, children: [
                              OutlinedButton(onPressed: () => _findingAction('fix', r), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 27), padding: const EdgeInsets.symmetric(horizontal: 7), textStyle: const TextStyle(fontSize: 9)), child: const Text('Create Fixing')),
                              OutlinedButton(onPressed: () => _findingAction('ncr', r), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 27), padding: const EdgeInsets.symmetric(horizontal: 7), textStyle: const TextStyle(fontSize: 9)), child: const Text('Generate NCR')),
                              OutlinedButton(onPressed: () => _findingAction('capa', r), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 27), padding: const EdgeInsets.symmetric(horizontal: 7), textStyle: const TextStyle(fontSize: 9)), child: const Text('Generate CAPA')),
                              OutlinedButton(onPressed: () => _findingAction('rca', r), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 27), padding: const EdgeInsets.symmetric(horizontal: 7), textStyle: const TextStyle(fontSize: 9)), child: const Text('Start RCA')),
                            ]))
                          ]))
                      .toList()))),
      ]));
  String _findingStatus(Map<String, dynamic> row) {
    final raw = '${row['status'] ?? row['approval_status'] ?? 'open'}'.toLowerCase().replaceAll('_', ' ');
    const options = ['Open', 'Under Review', 'Root Cause Analysis', 'Fixing Assigned', 'Corrective Action', 'Verification Pending', 'Closed'];
    return options.firstWhere((option) => option.toLowerCase() == raw, orElse: () => 'Open');
  }
  Widget _countPill(String value) => Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Color(0xFFEFF6FF), shape: BoxShape.circle), child: Text(value, style: const TextStyle(fontSize: 9, color: Color(0xFF2563EB), fontWeight: FontWeight.w700)));
  Widget _ncrPill(String value) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFF1F0), borderRadius: BorderRadius.circular(4)), child: Text(value, style: const TextStyle(fontSize: 9, color: Color(0xFFFF4D4F))));
  Widget _severityPill(String value) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(4)), child: Text(value.toUpperCase(), style: const TextStyle(fontSize: 9, color: Color(0xFFD48806))));
  Widget _plainPill(String value) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(4)), child: Text(value.toUpperCase(), style: const TextStyle(fontSize: 9, color: Color(0xFF475569))));
  Widget _fixingTable({bool capa = false}) => Container(
      height: 225,
      width: double.infinity,
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.all(14), child: Text(capa ? 'Corrective & Preventive Actions' : 'Corrective & Preventive Fixings', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)))),
        const Divider(height: 1),
        Expanded(child: fixings.isEmpty
          ? const Center(child: Text('No data'))
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Fixing ID')),
                    DataColumn(label: Text('Linked Finding')),
                    DataColumn(label: Text('Finding Title')),
                    DataColumn(label: Text('Assigned Engineer')),
                    DataColumn(label: Text('Due Date')),
                    DataColumn(label: Text('Approval Status')),
                    DataColumn(label: Text('Workflow')),
                    DataColumn(label: Text('Actions'))
                  ],
                  rows: fixings
                      .map((r) => DataRow(cells: [
                            DataCell(Text('${r['fixing_id'] ?? r['id']}')),
                            DataCell(
                                Text('${r['finding_id'] ?? r['observation']}')),
                            DataCell(Text(
                                '${r['finding_title'] ?? r['corrective_action'] ?? ''}')),
                            DataCell(Text(
                                '${r['assigned_engineer_name'] ?? r['assigned_engineer'] ?? ''}')),
                            DataCell(Text('${r['due_date'] ?? ''}')),
                            DataCell(SizedBox(width: 126, height: 30, child: DropdownButtonFormField<String>(
                              initialValue: _workflowStatus(r),
                              isDense: true,
                              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 5)),
                              items: const ['Assigned', 'In Progress', 'Submitted', 'Approved', 'Rejected', 'Closed'].map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 10)))).toList(),
                              onChanged: (value) { if (value != null) _run(() => service.transitionFixing(r['id'], _workflowValue(value))); },
                            ))),
                            DataCell(_workflowPill(_workflowStatus(r))),
                            DataCell(OutlinedButton(
                                onPressed: () => _run(() => service
                                    .transitionFixing(r['id'], 'verified')),
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 27), padding: const EdgeInsets.symmetric(horizontal: 9), textStyle: const TextStyle(fontSize: 10)),
                                child: const Text('Verify')))
                          ]))
                      .toList()))),
      ]));
  String _workflowStatus(Map<String, dynamic> row) {
    final raw = '${row['approval_status'] ?? row['status'] ?? 'Assigned'}'.replaceAll('_', ' ').trim();
    return raw.isEmpty ? 'Assigned' : raw.split(' ').map((part) => part.isEmpty ? '' : '${part[0].toUpperCase()}${part.substring(1)}').join(' ');
  }
  String _workflowValue(String label) => label.toLowerCase().replaceAll(' ', '_');
  Widget _workflowPill(String value) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(4)), child: Text(value, style: const TextStyle(fontSize: 9, color: Color(0xFF2563EB))));
  Widget _rcaCards() {
    final rows = findings
        .where((e) =>
            '${e['status']}' == 'root_cause_analysis' ||
            '${e['root_cause']}'.trim().isNotEmpty)
        .toList();
    return rows.isEmpty
        ? const Padding(padding: EdgeInsets.all(55), child: Center(child: Text('No RCA started yet. Use Start RCA from a finding row.')))
        : Wrap(
            spacing: 12,
            runSpacing: 12,
            children: rows
                .map((r) => Container(
                    width: 320,
                    padding: const EdgeInsets.all(16),
                    decoration: _box(),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${r['finding_id'] ?? r['id']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F2A55))),
                          const SizedBox(height: 10),
                          Text('${r['defect_title'] ?? r['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          Wrap(spacing: 4, children: [_workflowPill('${r['severity'] ?? 'welding defect'}'), _workflowPill('${r['status'] ?? 'Corrective Action'}')]),
                          const SizedBox(height: 10),
                          _rcaNote('Root Cause', '${r['root_cause'] ?? 'RCA pending'}', const Color(0xFFE0F2FE), const Color(0xFF60A5FA)),
                          const SizedBox(height: 8),
                          _rcaNote('Recommended Fix', '${r['recommended_fix'] ?? r['corrective_action'] ?? 'No recommended fix yet.'}', const Color(0xFFF0FDF4), const Color(0xFF86EFAC)),
                          const SizedBox(height: 9),
                          OutlinedButton.icon(onPressed: () => _findingAction('fix', r), icon: const Icon(Icons.build_outlined, size: 13), label: const Text('Create Fixing'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 28), textStyle: const TextStyle(fontSize: 10))),
                        ])))
                .toList());
  }
  Widget _rcaNote(String title, String text, Color bg, Color border) => Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: bg, border: Border.all(color: border), borderRadius: BorderRadius.circular(6)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55))), const SizedBox(height: 5), Text(text, style: const TextStyle(fontSize: 10))]));

  Widget _rcaDashboard() {
    final rows = findings
        .where((e) =>
            '${e['status']}' == 'root_cause_analysis' ||
            '${e['root_cause']}'.trim().isNotEmpty)
        .toList();
    return Column(children: [
      LayoutBuilder(builder: (_, s) {
        final w =
            s.maxWidth > 850 ? (s.maxWidth - 50) / 6 : (s.maxWidth - 12) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _metric('Total RCA Cases', rows.length, w),
          _metric('Open RCA',
              rows.where((e) => '${e['status']}' != 'closed').length, w),
          _metric('Closed RCA',
              rows.where((e) => '${e['status']}' == 'closed').length, w),
          _metric('Critical Issues',
              rows.where((e) => '${e['severity']}' == 'critical').length, w),
          _metric('CAPA Pending', fixings.length, w),
          _metric('Overdue Actions', stats['overdue_fixings'] ?? 0, w)
        ]);
      }),
      const SizedBox(height: 16),
      _rcaCards()
    ]);
  }

  Future<void> _findingAction(String action, Map<String, dynamic> r) async {
    if (action == 'rca') {
      final c = TextEditingController(text: '${r['root_cause'] ?? ''}');
      await showDialog(
          context: context,
          builder: (x) => AlertDialog(
                  title: const Text('Start Root Cause Analysis'),
                  content: TextField(
                      controller: c,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          labelText: 'Initial root cause')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(x),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          Navigator.pop(x);
                          _run(() => service.startRca(r['id'], c.text));
                        },
                        child: const Text('Start RCA'))
                  ]));
      c.dispose();
      return;
    }
    if (action == 'fix') {
      await _run(() => service.assignFixing(r['id'], {
            'corrective_action':
                r['corrective_action'] ?? 'Corrective action required',
            'preventive_action': r['preventive_action'] ?? ''
          }));
    }
    if (action == 'capa') {
      await _run(() => service.generateCapa(r['id'], {
            'corrective_action':
                r['corrective_action'] ?? 'Corrective action required',
            'preventive_action': r['preventive_action'] ?? ''
          }));
    }
    if (action == 'ncr') await _run(() => service.createDefect(r['id']));
  }

  Future<void> _run(Future<void> Function() call) async {
    try {
      await call();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Quality workflow updated.')));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Widget _simpleList(String title, List<Map<String, dynamic>> rows) =>
      Container(
          padding: const EdgeInsets.all(16),
          decoration: _box(),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const Divider(),
            if (rows.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(50),
                  child: Center(child: Text('No data')))
            else
              for (final r in rows)
                ListTile(
                    title: Text(
                        '${r['defect_title'] ?? r['action'] ?? r['finding_id'] ?? ''}'),
                    subtitle: Text('${r['status'] ?? r['details'] ?? ''}'))
          ]));
  Widget _auditTable() => Container(height: 300, decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Padding(padding: EdgeInsets.all(14), child: Text('Audit Trail', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)))),
    const Divider(height: 1),
    Expanded(child: logs.isEmpty ? const Center(child: Text('No audit activity found.')) : SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
      headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)), headingTextStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700), columnSpacing: 24,
      columns: const [DataColumn(label: Text('Time')), DataColumn(label: Text('Finding')), DataColumn(label: Text('Fixing')), DataColumn(label: Text('Action')), DataColumn(label: Text('From')), DataColumn(label: Text('To')), DataColumn(label: Text('Actor')), DataColumn(label: Text('Notes'))],
      rows: logs.map((r) => DataRow(cells: [
        DataCell(Text('${r['created_at'] ?? r['timestamp'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(Text('${r['finding_id'] ?? r['observation'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(Text('${r['fixing_id'] ?? r['fixing'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(_workflowPill('${r['action'] ?? 'UPDATED'}')), DataCell(Text('${r['from_status'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(Text('${r['to_status'] ?? r['status'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(Text('${r['actor_name'] ?? r['actor'] ?? ''}', style: const TextStyle(fontSize: 10))), DataCell(SizedBox(width: 150, child: Text('${r['notes'] ?? r['details'] ?? ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)))),
      ])).toList(),
    ))),
  ]));
  Widget _analytics() => LayoutBuilder(builder: (_, s) {
        final w =
            s.maxWidth >= 700 ? (s.maxWidth - 36) / 4 : (s.maxWidth - 12) / 2;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Wrap(spacing: 12, runSpacing: 12, children: [
          _metric(
              'Open Findings',
              stats['open'] ??
                  findings.where((e) => '${e['status']}' != 'closed').length,
              w),
          _metric('Pending Fixings', stats['pending_fixings'] ?? 0, w),
          _metric('NCR Required', stats['ncr_required'] ?? 0, w),
          _metric('Overdue Actions', stats['overdue_fixings'] ?? 0, w)
        ]), const SizedBox(height: 16), LayoutBuilder(builder: (_, width) => width.maxWidth > 700 ? Row(children: [Expanded(child: _severityCard()), const SizedBox(width: 12), Expanded(child: _healthCard())]) : Column(children: [_severityCard(), const SizedBox(height: 12), _healthCard()])),]);
      });
  Widget _severityCard() => Container(height: 198, padding: const EdgeInsets.all(16), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Severity Distribution', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)), const Divider(), for (final item in const [('Low', Color(0xFF52C41A)), ('Medium', Color(0xFFFACC15)), ('High', Color(0xFFFF7A45)), ('Critical', Color(0xFFFF4D4F))]) ...[Row(children: [Text(item.$1, style: const TextStyle(fontSize: 10)), const Spacer(), Text('${findings.where((r) => '${r['severity']}'.toLowerCase() == item.$1.toLowerCase()).length}', style: const TextStyle(fontSize: 10))]), const SizedBox(height: 4), LinearProgressIndicator(value: findings.isEmpty ? 0 : findings.where((r) => '${r['severity']}'.toLowerCase() == item.$1.toLowerCase()).length / findings.length, minHeight: 5, color: item.$2, backgroundColor: const Color(0xFFF1F5F9)), const SizedBox(height: 9)] ]));
  Widget _healthCard() => Container(height: 198, padding: const EdgeInsets.all(16), decoration: _box(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Workflow Health', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)), const Divider(), _healthLine('Findings reported', findings.length, const Color(0xFF2563EB)), _healthLine('Fixings in progress', fixings.where((r) => '${r['status']}'.contains('progress')).length, const Color(0xFFF59E0B)), _healthLine('Pending verification', fixings.where((r) => '${r['approval_status']}'.contains('pending')).length, const Color(0xFFA855F7)), _healthLine('Closed findings', findings.where((r) => '${r['status']}'.contains('closed')).length, const Color(0xFF52C41A))]));
  Widget _healthLine(String label, int value, Color color) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 10), Expanded(child: Text('$label: $value', style: const TextStyle(fontSize: 10)))]));
  Widget _metric(String t, dynamic v, double w) => Container(
      width: w,
      height: 90,
      padding: const EdgeInsets.all(15),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const Spacer(),
        Text('$v',
            style: const TextStyle(fontSize: 20, color: Color(0xFF2563EB)))
      ]));
  Future<void> _createDialog() async {
    final key = GlobalKey<FormState>();
    final fields = <String, TextEditingController>{
      for (final n in [
        'title',
        'category',
        'department',
        'area',
        'location',
        'asset',
        'observation',
        'description',
        'root',
        'immediate',
        'corrective',
        'preventive',
        'engineer',
        'reported',
        'cost'
      ])
        n: TextEditingController()
    };
    String severity = 'medium', priority = 'normal', status = 'open';
    bool verify = false;
    final attachments = <PlatformFile>[];
    Widget input(String name, String label,
            {int lines = 1, bool required = false}) =>
        TextFormField(
            controller: fields[name],
            maxLines: lines,
            validator: required
                ? (v) => (v == null || v.trim().isEmpty)
                    ? '$label is required'
                    : null
                : null,
            decoration: InputDecoration(
                labelText: required ? '$label *' : label,
                alignLabelWithHint: lines > 1));
    Widget card(String title, List<Widget> children) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: _box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const Divider(),
          ...children
        ]));
    Widget pair(Widget a, Widget b) => LayoutBuilder(
        builder: (_, s) => s.maxWidth < 620
            ? Column(children: [a, const SizedBox(height: 10), b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 12),
                Expanded(child: b)
              ]));
    Future<void> pickAttachments(StateSetter setModal) async {
      try {
        final selected = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: const ['jpg', 'jpeg', 'png', 'gif', 'mp4'],
            allowMultiple: true,
            withData: true);
        if (selected == null || !mounted) return;
        if (selected.files.any((file) => file.size > 5 * 1024 * 1024)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Each evidence file must be 5 MB or smaller.')));
          return;
        }
        if (attachments.length + selected.files.length > 5) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('You can add a maximum of five evidence files.')));
          return;
        }
        setModal(() => attachments.addAll(selected.files));
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('Could not open the file picker. Please try again.')));
        }
      }
    }

    Future<void> save({bool draft = false}) async {
      if (!draft && !(key.currentState?.validate() ?? false)) return;
      try {
        await service.create({
          'defect_title': fields['title']!.text,
          'defect_category': fields['category']!.text,
          'department': fields['department']!.text,
          'inspection_area': fields['area']!.text,
          'location': fields['location']!.text,
          'product_asset': fields['asset']!.text,
          'defect_description':
              '${fields['observation']!.text}\n${fields['description']!.text}'
                  .trim(),
          'root_cause': fields['root']!.text,
          'immediate_action': fields['immediate']!.text,
          'corrective_action': fields['corrective']!.text,
          'preventive_action': fields['preventive']!.text,
          'assigned_to': fields['engineer']!.text,
          'reported_by': fields['reported']!.text,
          'estimated_repair_cost': fields['cost']!.text,
          'verification_required': verify,
          'severity': severity,
          'priority': priority,
          'observation_type': 'defect',
          'status': draft ? 'draft' : status,
        });
        if (!mounted) return;
        Navigator.of(context).pop();
        await load();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                draft ? 'Finding saved as draft.' : 'Finding submitted.')));
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    await showDialog(
        context: context,
        builder: (c) => StatefulBuilder(
            builder: (c, setModal) => Dialog(
                insetPadding: const EdgeInsets.all(14),
                child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: 1050, maxHeight: 820),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                          child: Row(children: [
                            const Expanded(
                                child: Text('Create Quality Finding',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800))),
                            OutlinedButton.icon(
                                onPressed: () => setModal(() {
                                      if (fields['description']!
                                          .text
                                          .trim()
                                          .isEmpty) {
                                        fields['description']!.text =
                                            'Quality finding reported for ${fields['title']!.text.trim().isEmpty ? 'the selected work area' : fields['title']!.text.trim()}.';
                                      }
                                      if (fields['corrective']!
                                          .text
                                          .trim()
                                          .isEmpty) {
                                        fields['corrective']!.text =
                                            'Inspect the affected area, contain the issue, and complete the corrective action.';
                                      }
                                      if (fields['root']!.text.trim().isEmpty) {
                                        fields['root']!.text =
                                            'To be confirmed during the quality investigation.';
                                      }
                                    }),
                                icon: const Icon(Icons.auto_awesome, size: 15),
                                label: const Text('AI Suggest')),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                                onPressed: () => ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(
                                        content: Text(
                                            'Voice input is not configured for this deployment.'))),
                                icon: const Icon(Icons.mic_none, size: 15),
                                label: const Text('Voice Input')),
                            IconButton(
                                onPressed: () => Navigator.pop(c),
                                icon: const Icon(Icons.close))
                          ])),
                      const Divider(height: 1),
                      Expanded(
                          child: Form(
                              key: key,
                              child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(children: [
                                    card('Basic Finding Information', [
                                      pair(
                                          input('title', 'Defect Title',
                                              required: true),
                                          input('category', 'Defect Category',
                                              required: true)),
                                      const SizedBox(height: 10),
                                      pair(
                                          input('department', 'Department',
                                              required: true),
                                          input('area', 'Inspection Area',
                                              required: true)),
                                      const SizedBox(height: 10),
                                      pair(
                                          input('location', 'Work Location'),
                                          input('asset', 'Product / Asset',
                                              required: true)),
                                      const SizedBox(height: 10),
                                      pair(
                                          DropdownButtonFormField<String>(
                                              initialValue: severity,
                                              decoration: const InputDecoration(
                                                  labelText: 'Severity *'),
                                              items: [
                                                'low',
                                                'medium',
                                                'high',
                                                'critical'
                                              ]
                                                  .map((v) => DropdownMenuItem(
                                                      value: v, child: Text(v)))
                                                  .toList(),
                                              onChanged: (v) => setModal(
                                                  () => severity = v!)),
                                          DropdownButtonFormField<String>(
                                              initialValue: priority,
                                              decoration: const InputDecoration(
                                                  labelText: 'Priority *'),
                                              items: [
                                                'low',
                                                'normal',
                                                'high',
                                                'urgent'
                                              ]
                                                  .map((v) => DropdownMenuItem(
                                                      value: v, child: Text(v)))
                                                  .toList(),
                                              onChanged: (v) => setModal(
                                                  () => priority = v!)))
                                    ]),
                                    card('Defect Description', [
                                      input(
                                          'observation', 'Observation Details',
                                          lines: 3),
                                      const SizedBox(height: 10),
                                      input('description', 'Defect Description',
                                          lines: 3, required: true),
                                      const SizedBox(height: 10),
                                      pair(
                                          input('root', 'Root Cause', lines: 3),
                                          input('immediate',
                                              'Immediate Action Taken',
                                              lines: 3))
                                    ]),
                                    card(
                                        'Quality Fixings & Corrective Actions',
                                        [
                                          pair(
                                              input('corrective',
                                                  'Corrective Action',
                                                  lines: 3, required: true),
                                              input('preventive',
                                                  'Preventive Action',
                                                  lines: 3)),
                                          const SizedBox(height: 10),
                                          pair(
                                              input('engineer',
                                                  'Assigned Engineer'),
                                              input('reported', 'Reported By')),
                                          SwitchListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: const Text(
                                                  'Verification Required'),
                                              value: verify,
                                              onChanged: (v) =>
                                                  setModal(() => verify = v))
                                        ]),
                                    card('Image & Video Evidence', [
                                      InkWell(
                                          onTap: () =>
                                              pickAttachments(setModal),
                                          borderRadius:
                                              BorderRadius.circular(7),
                                          child: Container(
                                            height: 110,
                                            width: double.infinity,
                                            decoration: BoxDecoration(
                                                border: Border.all(
                                                    color: const Color(
                                                        0xFF2563EB)),
                                                borderRadius:
                                                    BorderRadius.circular(7)),
                                            child: const Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                      Icons
                                                          .cloud_upload_outlined,
                                                      color: Color(0xFF2563EB),
                                                      size: 34),
                                                  Text(
                                                      'Click to select image or video evidence'),
                                                  Text(
                                                      'JPG, PNG, GIF, MP4 · Maximum 5 files, 5MB each',
                                                      style: TextStyle(
                                                          fontSize: 10,
                                                          color: Color(
                                                              0xFF64748B)))
                                                ]),
                                          )),
                                      if (attachments.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        for (final file in attachments)
                                          ListTile(
                                              dense: true,
                                              leading: const Icon(
                                                  Icons.attach_file,
                                                  size: 17),
                                              title: Text(file.name,
                                                  overflow:
                                                      TextOverflow.ellipsis),
                                              subtitle: Text(
                                                  '${(file.size / 1024).toStringAsFixed(1)} KB'),
                                              trailing: IconButton(
                                                  onPressed: () => setModal(
                                                      () => attachments
                                                          .remove(file)),
                                                  tooltip: 'Remove evidence',
                                                  icon: const Icon(Icons.close,
                                                      size: 18))),
                                      ],
                                    ]),
                                    card('Workflow & Cost / Risk Analysis', [
                                      pair(
                                          DropdownButtonFormField<String>(
                                              initialValue: status,
                                              decoration: const InputDecoration(
                                                  labelText: 'Workflow Status'),
                                              items: [
                                                'open',
                                                'under_review',
                                                'assigned',
                                                'in_progress',
                                                'pending_verification',
                                                'closed'
                                              ]
                                                  .map((v) => DropdownMenuItem(
                                                      value: v, child: Text(v)))
                                                  .toList(),
                                              onChanged: (v) =>
                                                  setModal(() => status = v!)),
                                          input(
                                              'cost', 'Estimated Repair Cost'))
                                    ]),
                                  ])))),
                      Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton(
                                    onPressed: () => Navigator.pop(c),
                                    child: const Text('Cancel')),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                    onPressed: () => save(draft: true),
                                    child: const Text('Save Draft')),
                                const SizedBox(width: 8),
                                FilledButton(
                                    onPressed: save,
                                    child: const Text('Submit Finding'))
                              ]))
                    ])))));
    for (final x in fields.values) {
      x.dispose();
    }
  }
}

BoxDecoration _box() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
