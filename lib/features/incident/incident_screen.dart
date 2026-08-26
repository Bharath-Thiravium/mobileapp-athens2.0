import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/incident_service.dart';

class IncidentScreen extends StatefulWidget {
  const IncidentScreen({super.key});

  @override
  State<IncidentScreen> createState() => _IncidentScreenState();
}

class _IncidentScreenState extends State<IncidentScreen> {
  late final IncidentService service;
  IncidentDashboardData? data;
  String? error;
  bool loading = true;
  int tab = 0;
  final scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    service = IncidentService(context.read<AuthProvider>().api);
    load();
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? editingIncident;

  void selectTab(int value) {
    setState(() {
      tab = value;
      if (value == 2) editingIncident = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) scrollController.jumpTo(0);
    });
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      data = await service.dashboard();
    } on ApiException catch (exception) {
      error = exception.message;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: load,
      child: ListView(
          key: const PageStorageKey('incident-module-root'),
          controller: scrollController,
          padding: const EdgeInsets.all(18),
          children: [
            Row(children: [
              const Expanded(
                  child: Text('Incident Management',
                      style: TextStyle(
                          fontSize: 21, fontWeight: FontWeight.w800))),
              OutlinedButton.icon(
                  onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                              title: const Text('Incident Management Help'),
                              content: const Text(
                                  'Use Create Incident to report a new incident. Required fields are marked with an asterisk. You can add up to five attachments, each no larger than 5 MB.'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Close')),
                              ])),
                  icon: const Icon(Icons.help_outline, size: 15),
                  label: const Text('Help')),
              const SizedBox(width: 9),
              FilledButton.icon(
                  onPressed: () => selectTab(2),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB)),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Create Incident'))
            ]),
            const SizedBox(height: 18),
            Row(children: [
              _Tab('Dashboard', Icons.dashboard_outlined, tab == 0,
                  () => selectTab(0)),
              _Tab('All Incidents', Icons.list, tab == 1, () => selectTab(1)),
              _Tab('Create Incident', Icons.add, tab == 2, () => selectTab(2)),
            ]),
            const Divider(height: 1),
            const SizedBox(height: 14),
            _tabContent(),
          ]));

  Widget _tabContent() {
    if (tab == 1) {
      return IncidentListView(
          service: service,
          onEdit: (row) => setState(() { editingIncident = row; tab = 2; }));
    }
    if (tab == 2) {
      return IncidentCreateForm(
          key: ValueKey(editingIncident?['id'] ?? editingIncident?['incident_id'] ?? 'new'),
          service: service,
          initialData: editingIncident,
          onDone: () {
            setState(() { tab = 1; editingIncident = null; });
            load();
          });
    }
    // tab == 0: dashboard
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
              onPressed: loading ? null : load,
              icon: const Icon(Icons.refresh, size: 15),
              label: const Text('Refresh dashboard'))),
      const SizedBox(height: 16),
      if (loading)
        const Padding(
            padding: EdgeInsets.all(80),
            child: Center(child: CircularProgressIndicator()))
      else if (error != null)
        _message(error!)
      else if (data != null) ...[
        LayoutBuilder(builder: (_, size) {
          final width = size.maxWidth >= 850
              ? (size.maxWidth - 36) / 4
              : size.maxWidth >= 480
                  ? (size.maxWidth - 12) / 2
                  : size.maxWidth;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _Metric('Total Incidents', '${data!.total}',
                Icons.warning_amber, const Color(0xFF1677FF), width),
            _Metric('Open Incidents', '${data!.open}', Icons.schedule,
                const Color(0xFFFA8C16), width),
            _Metric('Closure Rate', '${data!.closureRate.toStringAsFixed(1)}%',
                Icons.trending_up, const Color(0xFF52C41A), width),
            _Metric('Overdue Incidents', '${data!.overdue}',
                Icons.event_busy, const Color(0xFFFF4D4F), width),
          ]);
        }),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (_, size) {
          final width = size.maxWidth >= 720
              ? (size.maxWidth - 24) / 3
              : size.maxWidth;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _RingCard('Closure Rate', data!.closureRate, width),
            _RingCard('Open Rate',
                data!.total == 0 ? 0 : data!.open * 100 / data!.total, width),
            _RingCard('Overdue Rate', data!.overdueRate, width),
          ]);
        }),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (_, size) {
          final width = size.maxWidth >= 720
              ? (size.maxWidth - 12) / 2
              : size.maxWidth;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _DistributionCard(
                title: 'Incidents by Severity',
                values: data!.severity,
                width: width),
            _DistributionCard(
                title: 'Incidents by Status',
                values: data!.statuses,
                width: width),
          ]);
        }),
        const SizedBox(height: 18),
        _MonthlyCard(values: data!.monthly),
        const SizedBox(height: 18),
        const _RiskMatrixCard(),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (_, size) {
          final width = size.maxWidth >= 720
              ? (size.maxWidth - 12) / 2
              : size.maxWidth;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _SummaryTable(
                title: 'Severity Summary',
                heading: 'Severity',
                values: data!.severity,
                total: data!.total,
                width: width),
            _SummaryTable(
                title: 'Status Summary',
                heading: 'Status',
                values: data!.statuses,
                total: data!.total,
                width: width),
          ]);
        }),
        const SizedBox(height: 18),
        _KpiFooter(data: data!),
      ],
    ]);
  }

  // Retained only until the API exposes dashboard filter parameters.
  // ignore: unused_element
  Widget _filters() => Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            const Text('Filters:',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(
                width: 220,
                child: TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                        suffixIcon: Icon(Icons.date_range, size: 16),
                        hintText: 'Start date     –  End date'))),
            SizedBox(
                width: 190,
                child: DropdownButtonFormField<String>(
                    initialValue: 'all',
                    items: const [
                      DropdownMenuItem(
                          value: 'all', child: Text('All Departments'))
                    ],
                    onChanged: null))
          ]));

  Widget _message(String text) => Container(
      padding: const EdgeInsets.all(40),
      decoration: _cardDecoration(),
      child: Center(child: Text(text, textAlign: TextAlign.center)));
}

class IncidentListView extends StatefulWidget {
  const IncidentListView({super.key, required this.service, required this.onEdit});
  final IncidentService service;
  final void Function(Map<String, dynamic>) onEdit;
  @override
  State<IncidentListView> createState() => _IncidentListViewState();
}

class _IncidentListViewState extends State<IncidentListView> {
  List<Map<String, dynamic>> rows = const [];
  bool loading = true;
  String query = '';
  String type = 'all';
  String severity = 'all';
  String status = 'all';
  String startDate = '';
  String endDate = '';
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      rows = await widget.service.incidents();
    } on ApiException catch (exception) {
      error = exception.message;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = rows.where((r) {
      final matchesQuery = query.isEmpty ||
          r.values.join(' ').toLowerCase().contains(query.toLowerCase());
      return matchesQuery &&
          (type == 'all' || '${r['incident_type']}' == type) &&
          (severity == 'all' || '${r['severity_level']}' == severity) &&
          (status == 'all' || '${r['status']}' == status);
    }).toList();
    final types = rows
        .map((r) => '${r['incident_type'] ?? ''}')
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final severities = rows
        .map((r) => '${r['severity_level'] ?? ''}')
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final statuses = rows
        .map((r) => '${r['status'] ?? ''}')
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return Column(children: [
      Container(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            SizedBox(
                width: 260,
                child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(
                        suffixIcon: Icon(Icons.search, size: 16),
                        hintText: 'Search incidents...'))),
            SizedBox(
                width: 150,
                child: _listFilter('Type', type, types,
                    (value) => setState(() => type = value))),
            SizedBox(
                width: 150,
                child: _listFilter('Severity', severity, severities,
                    (value) => setState(() => severity = value))),
            SizedBox(
                width: 150,
                child: _listFilter('Status', status, statuses,
                    (value) => setState(() => status = value))),
            SizedBox(width: 260, child: Row(children: [Expanded(child: TextField(onChanged: (value) => setState(() => startDate = value), decoration: const InputDecoration(hintText: 'Start Date'))), const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_right_alt, size: 16)), Expanded(child: TextField(onChanged: (value) => setState(() => endDate = value), decoration: const InputDecoration(hintText: 'End Date', suffixIcon: Icon(Icons.calendar_today_outlined, size: 14))))])),
          ])),
      const SizedBox(height: 12),
      Container(
          decoration: _cardDecoration(),
          child: loading
              ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              : error != null
                  ? Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(error!)))
                  : visible.isEmpty
                      ? const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No incidents found')))
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SingleChildScrollView(
                            child: DataTable(
                              headingRowColor: const WidgetStatePropertyAll(Color(0xFFF8FAFC)),
                              dataRowMinHeight: 54,
                              dataRowMaxHeight: 54,
                              columns: const [
                                DataColumn(label: Text('Incident ID')),
                                DataColumn(label: Text('Title')),
                                DataColumn(label: Text('Type')),
                                DataColumn(label: Text('Severity')),
                                DataColumn(label: Text('Status')),
                                DataColumn(label: Text('Location')),
                                DataColumn(label: Text('Department')),
                                DataColumn(label: Text('Reporter')),
                                DataColumn(label: Text('Investigator')),
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('Days Since')),
                                DataColumn(label: Text('Risk Level')),
                                DataColumn(label: Text('Risk Score')),
                                DataColumn(label: Text('Priority')),
                                DataColumn(label: Text('Est. Cost')),
                                DataColumn(label: Text('Business Impact')),
                                DataColumn(label: Text('Regulatory')),
                                DataColumn(label: Text('Escalation')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: visible.map((r) => DataRow(cells: [
                                DataCell(SelectableText('${r['incident_id'] ?? r['id'] ?? ''}', style: const TextStyle(color: Color(0xFF1677FF), fontWeight: FontWeight.w600))),
                                DataCell(SelectableText('${r['title'] ?? ''}')),
                                DataCell(_tag('${r['incident_type'] ?? ''}', const Color(0xFFFFF7E6), const Color(0xFFD48806))),
                                DataCell(_tag('${r['severity_level'] ?? ''}', const Color(0xFFE6F4FF), const Color(0xFF1677FF))),
                                DataCell(_tag('${r['status'] ?? ''}', const Color(0xFFFFF7E6), const Color(0xFFD48806))),
                                DataCell(SelectableText('${r['location'] ?? ''}')),
                                DataCell(SelectableText('${r['department'] ?? ''}')),
                                DataCell(SelectableText('${r['reporter_name'] ?? r['reported_by_name'] ?? ''}')),
                                DataCell(_tag('${r['investigator_name'] ?? r['investigator'] ?? '—'}', const Color(0xFFE6F4FF), const Color(0xFF1677FF))),
                                DataCell(SelectableText('${r['incident_date'] ?? r['date_time'] ?? ''}')),
                                DataCell(SelectableText('${r['days_since'] ?? '—'}')),
                                DataCell(_tag('${r['risk_level'] ?? 'Not Assessed'}', const Color(0xFFF8FAFC), const Color(0xFF64748B))),
                                DataCell(SelectableText('${r['risk_score'] ?? '—'}')),
                                DataCell(_tag('${r['priority'] ?? '—'}', const Color(0xFFE6F4FF), const Color(0xFF1677FF))),
                                DataCell(SelectableText('${r['estimated_cost'] ?? r['est_cost'] ?? '0.00'}', style: const TextStyle(color: Color(0xFF389E0D)))),
                                DataCell(SelectableText('${r['business_impact'] ?? '—'}')),
                                DataCell(_tag('${r['regulatory_framework'] ?? r['regulatory'] ?? 'Internal'}', const Color(0xFFF6FFED), const Color(0xFF389E0D))),
                                DataCell(_tag('${r['escalation_level'] ?? r['escalation'] ?? '—'}', const Color(0xFFF6FFED), const Color(0xFF389E0D))),
                                DataCell(PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert, size: 18),
                                  onSelected: (choice) {
                                    if (choice == 'Edit') {
                                      widget.onEdit(r);
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$choice: ${r['incident_id'] ?? r['id']}')));
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'View', child: Text('View Details')),
                                    PopupMenuItem(value: 'Edit', child: Text('Edit')),
                                    PopupMenuItem(value: 'Close', child: Text('Close Incident')),
                                  ],
                                )),
                              ])).toList(),
                            ),
                          ),
                        )),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text('${visible.length} incidents', style: const TextStyle(fontSize: 11)),
        ]),
      ),
    ]);
  }

  Widget _tag(String text, Color background, Color foreground) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(5)), child: Text(text.replaceAll('_', ' '), style: TextStyle(fontSize: 10, color: foreground)));

  Widget _listFilter(String label, String value, List<String> options,
          ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem(value: 'all', child: Text('All')),
            ...options.map((option) =>
                DropdownMenuItem(value: option, child: Text(option))),
          ],
          onChanged: (next) => next == null ? null : onChanged(next));
}

class IncidentCreateForm extends StatefulWidget {
  const IncidentCreateForm(
      {super.key, required this.service, required this.onDone, this.initialData});
  final IncidentService service;
  final VoidCallback onDone;
  final Map<String, dynamic>? initialData;
  @override
  State<IncidentCreateForm> createState() => _IncidentCreateFormState();
}

class _IncidentCreateFormState extends State<IncidentCreateForm> {
  final key = GlobalKey<FormState>();
  late final Map<String, dynamic> values;
  late final TextEditingController incidentDateTimeController;
  bool saving = false;
  late final Set<String> causes;
  final attachments = <PlatformFile>[];
  static const causeOptions = [
    'Operating equipment without authority',
    'Failure to warn',
    'Failure to secure',
    'Making safety devices inoperable',
    'Inadequate tools/equipment',
    'Inadequate engineering',
    'Using defective equipment',
    'Failure to use PPE',
    'Improper loading',
    'Improper placement',
    'Inadequate work standards',
    'Servicing equipment in operation',
    'Inadequate purchasing',
    'Inadequate maintenance',
    'Improper handling',
    'Slip of material',
    'Improper position for task',
    'Inadequate capability',
    'Lack of knowledge/training',
    'Lack of skill',
    'Stress',
    'Improper motivation',
    'Removing safety devices',
    'Horseplay',
    'Improper lifting',
    'Inadequate work leadership/supervision',
    'Under influence of alcohol and/or other substances',
    'Abuse and/or misuse',
    'Inadequate guards or barriers',
    'Inadequate or improper protective equipment',
    'Defective tools, equipment or materials',
    'Operating at improper speed',
    'Inadequate warning system',
    'Fire and explosion hazard',
    'Poor housekeeping/disorder',
    'Hazardous environmental conditions',
    'Noise exposure',
    'Radiation exposure',
    'High or low temperature exposure',
    'Inadequate or excess illumination',
    'Inadequate ventilation',
    'Wind storm',
    'High wind speed',
    'Wear and tear'
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.initialData ?? {};
    values = <String, dynamic>{
      'incident_type': 'near_miss',
      'severity_level': 'medium',
      ...{for (final e in d.entries) e.key: e.value},
    };
    incidentDateTimeController = TextEditingController(
        text: '${d['date_time_incident'] ?? d['date_time'] ?? ''}');
    final rawCauses = d['immediate_causes'];
    causes = rawCauses is List
        ? rawCauses.map((c) => '$c').toSet()
        : <String>{};
  }

  @override
  void dispose() {
    incidentDateTimeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
      key: key,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Create Incident Report',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          OutlinedButton(onPressed: widget.onDone, child: const Text('Cancel'))
        ]),
        const SizedBox(height: 12),
        _section('Translation / Voice Input', [
          _dropdown('Speech Language', 'speech_language',
              ['English', 'Tamil', 'Hindi']),
          const ListTile(
              leading: Icon(Icons.mic, color: Color(0xFF2563EB)),
              title: Text('Ready to capture voice input'),
              dense: true)
        ]),
        _section('Basic Information', [
          _field('Incident Title', 'title',
              required: true,
              hint: 'Worker Slip and Minor Injury While Working at Height'),
          _dateTimeField(),
          _field('Location', 'location',
              required: true,
              hint: 'Block A Exterior Wall, Athena Solutions Site'),
          _field('Department', 'department', required: true, hint: 'Logistics'),
          _field('Reporter Name', 'reporter_name',
              required: true, hint: 'Ragavi'),
          _dropdown('Type of Incident', 'incident_type',
              ['near_miss', 'injury', 'spill', 'fire', 'property_damage']),
          _dropdown('Severity Level', 'severity_level',
              ['low', 'medium', 'high', 'critical']),
          _field('Description', 'description', required: true, lines: 4),
        ]),
        _section('Additional Information', [
          _field('Immediate Action Taken', 'immediate_action_taken', lines: 3),
          _field('Potential Causes', 'potential_causes',
              lines: 3, hint: 'Wet Surface, Working at Height'),
        ]),
        _section(
            'Incident Reporting and Investigation Form — FM-EHS-26 · Rev. 01/08/2024',
            [
              _field('Incident Category', 'incident_category'),
              _field('Site Name', 'site_name'),
              _field('Customer Name', 'customer_name'),
              _field('PTW Number', 'ptw_number'),
              _field('SOP Reference', 'sop_reference', hint: 'EHS/SOP/COM/02'),
              _field('HIRA Format / Revision', 'hira_revision',
                  hint: 'FM-EHS-14'),
              for (final title in [
                '2. Injured Persons Involved',
                '3. Statement of Witnesses',
                '4. Witness and Rescue Persons Involved',
                '5. Investigation Team Involved',
                '6. Material Damage Details',
                '7. Details of First Aid Given',
                '8. Doctor and Hospital Details',
                '9. Final Conclusion of Incident Investigation'
              ])
                _field(title, title, lines: 3),
            ]),
        _section('10. Root Cause Analysis', [
          _field('Cause of Incident', 'cause_of_incident'),
          _field('Detailed Causes', 'detailed_causes', lines: 4),
          const Text('Immediate Causes — Check All Applicable',
              style: TextStyle(fontWeight: FontWeight.w700)),
          Wrap(
              spacing: 5,
              runSpacing: 2,
              children: causeOptions
                  .map((c) => SizedBox(
                      width: 310,
                      child: CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(c, style: const TextStyle(fontSize: 11)),
                          value: causes.contains(c),
                          onChanged: (v) => setState(() =>
                              v == true ? causes.add(c) : causes.remove(c)))))
                  .toList())
        ]),
        _section('11. Actions Planned', [
          _field('Documents Affected by Incident', 'documents_affected',
              lines: 3),
          _field('Incident Photo Notes', 'photo_notes', lines: 3)
        ]),
        _section('Risk Assessment', [
          _dropdown('Probability Score', 'probability_score',
              ['1', '2', '3', '4', '5']),
          _dropdown('Impact Score', 'impact_score', ['1', '2', '3', '4', '5']),
          _dropdown('Business Impact', 'business_impact',
              ['none', 'minimal', 'moderate', 'significant', 'severe']),
          _field('Production Impact (Hours)', 'production_impact_hours'),
          _field('Personnel Affected', 'personnel_affected_count')
        ]),
        _section('Financial Impact', [
          _field('Estimated Cost', 'estimated_cost', hint: r'$'),
          _dropdown('Cost Category', 'cost_category', [
            'medical',
            'property_damage',
            'property_repair',
            'equipment_replacement',
            'production_loss',
            'environmental_cleanup',
            'other'
          ])
        ]),
        _section('Regulatory & Compliance', [
          _dropdown('Regulatory Framework', 'regulatory_framework', [
            'osha',
            'iso_45001',
            'iso_14001',
            'local_regulation',
            'company_policy',
            'other'
          ]),
          _dropdown(
              'Regulatory Reportable', 'regulatory_reportable', ['Yes', 'No'])
        ]),
        _section('Environmental & Work Context', [
          _field('Weather Conditions', 'weather_conditions'),
          _field('Work Process', 'work_process'),
          _field('Work Permit Number', 'work_permit_number'),
          _dropdown('Safety Procedures Followed', 'safety_procedures_followed',
              ['Yes', 'No']),
          _field('Equipment Involved', 'equipment_involved', lines: 3),
          _field('Equipment Serial Numbers', 'equipment_serial_numbers'),
          _field('Environmental Factors', 'environmental_factors')
        ]),
        _section('Communication & Notifications', [
          _dropdown('Family Notified', 'family_notified', ['Yes', 'No']),
          _dropdown('Media Attention', 'media_attention', ['Yes', 'No'])
        ]),
        _section('Attachments & OCR', [_attachments()]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(
              onPressed: saving ? null : () => submit(draft: true),
              child: const Text('Save as Draft')),
          const SizedBox(width: 8),
          FilledButton.icon(
              onPressed: saving ? null : submit,
              icon: const Icon(Icons.send, size: 15),
              label: const Text('Submit Incident Report'))
        ]),
        const SizedBox(height: 30)
      ]));

  Future<void> _pickAttachments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'jpg',
            'jpeg',
            'png',
            'gif',
            'pdf',
            'doc',
            'docx',
            'mp4'
          ],
          allowMultiple: true,
          withData: true);
      if (result == null || !mounted) return;

      const maxBytes = 5 * 1024 * 1024;
      final tooLarge =
          result.files.where((file) => file.size > maxBytes).toList();
      if (tooLarge.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Each attachment must be 5 MB or smaller.')));
        return;
      }
      if (attachments.length + result.files.length > 5) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('You can attach a maximum of five files.')));
        return;
      }
      setState(() => attachments.addAll(result.files));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not open the file picker. Please try again.')));
      }
    }
  }

  Widget _attachments() => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFCBD5E1)),
          borderRadius: BorderRadius.circular(6)),
      child: Column(children: [
        InkWell(
            onTap: saving ? null : _pickAttachments,
            borderRadius: BorderRadius.circular(5),
            child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.upload_file, color: Color(0xFF2563EB)),
                  Text('Click to select files'),
                  Text(
                      'JPG, PNG, GIF, PDF, DOC, DOCX, MP4 · Maximum 5 files, 5MB each',
                      style: TextStyle(fontSize: 10, color: Color(0xFF64748B)))
                ]))),
        if (attachments.isNotEmpty) ...[
          const Divider(),
          for (final file in attachments)
            ListTile(
                dense: true,
                leading: const Icon(Icons.attach_file, size: 18),
                title: Text(file.name, overflow: TextOverflow.ellipsis),
                subtitle: Text('${(file.size / 1024).toStringAsFixed(1)} KB'),
                trailing: IconButton(
                    tooltip: 'Remove attachment',
                    onPressed: saving
                        ? null
                        : () => setState(() => attachments.remove(file)),
                    icon: const Icon(Icons.close, size: 18))),
        ]
      ]));

  Widget _section(String title, List<Widget> children) => Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: Color(0xFF1E3A5F))),
        const Divider(height: 22),
        LayoutBuilder(
            builder: (_, s) => Wrap(
                spacing: 14,
                runSpacing: 14,
                children: children
                    .map((w) => w is ListTile ||
                            w is Wrap ||
                            w is Container ||
                            w is Text
                        ? SizedBox(width: s.maxWidth, child: w)
                        : SizedBox(
                            width: s.maxWidth >= 700
                                ? (s.maxWidth - 14) / 2
                                : s.maxWidth,
                            child: w))
                    .toList()))
      ]));
  Widget _field(String label, String name,
          {bool required = false, int lines = 1, String? hint}) =>
      TextFormField(
          initialValue: '${values[name] ?? ''}',
          maxLines: lines,
          keyboardType: const {
            'estimated_cost',
            'production_impact_hours',
            'personnel_affected_count'
          }.contains(name)
              ? const TextInputType.numberWithOptions(decimal: true)
              : null,
          decoration: InputDecoration(
              labelText: '$label${required ? ' *' : ''}', hintText: hint),
          validator: required
              ? (v) =>
                  v == null || v.trim().isEmpty ? '$label is required' : null
              : null,
          onChanged: (v) => values[name] = v);

  Widget _dateTimeField() => TextFormField(
      controller: incidentDateTimeController,
      readOnly: true,
      decoration: const InputDecoration(
          labelText: 'Date and Time of Incident *',
          hintText: 'Select date and time',
          suffixIcon: Icon(Icons.calendar_month_outlined)),
      validator: (value) => value == null || value.trim().isEmpty
          ? 'Date and Time of Incident is required'
          : null,
      onTap: _pickIncidentDateTime);

  Future<void> _pickIncidentDateTime() async {
    final date = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDate: DateTime.now());
    if (date == null || !mounted) return;
    final time =
        await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null || !mounted) return;

    final selected = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final value = _localDateTimeValue(selected);
    setState(() {
      values['date_time_incident'] = value;
      incidentDateTimeController.text = value;
    });
  }

  String _localDateTimeValue(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    final offset = value.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    return '${value.year}-${two(value.month)}-${two(value.day)}T'
        '${two(value.hour)}:${two(value.minute)}:00'
        '$sign${two(offset.inHours.abs())}:${two(offset.inMinutes.abs() % 60)}';
  }

  Widget _dropdown(String label, String name, List<String> options) {
    final raw = values[name]?.toString() ?? '';
    // Match case-insensitively so API values like 'Injury' match option 'injury'
    final current = options.firstWhere(
        (o) => o.toLowerCase() == raw.toLowerCase(),
        orElse: () => options.first);
    return DropdownButtonFormField<String>(
        key: ValueKey('$name-$current'),
        initialValue: current,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: options
            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
            .toList(),
        onChanged: (v) => setState(() => values[name] = v));
  }
  Future<void> submit({bool draft = false}) async {
    if (!draft && !(key.currentState?.validate() ?? false)) return;
    setState(() => saving = true);
    try {
      const accepted = {
        'title',
        'description',
        'incident_type',
        'severity_level',
        'location',
        'department',
        'date_time_incident',
        'reporter_name',
        'immediate_action_taken',
        'potential_causes',
        'probability_score',
        'impact_score',
        'estimated_cost',
        'cost_category',
        'regulatory_framework',
        'regulatory_reportable',
        'business_impact',
        'production_impact_hours',
        'personnel_affected_count',
        'weather_conditions',
        'environmental_factors',
        'equipment_involved',
        'equipment_serial_numbers',
        'work_process',
        'work_permit_number',
        'safety_procedures_followed',
        'family_notified',
        'media_attention',
        'immediate_causes'
      };
      final payload = <String, dynamic>{
        for (final entry in values.entries)
          if (accepted.contains(entry.key) &&
              !const {
                'estimated_cost',
                'production_impact_hours',
                'personnel_affected_count'
              }.contains(entry.key) &&
              entry.value != null &&
              '${entry.value}'.isNotEmpty)
            entry.key: entry.value
      };
      // The incident API requires numeric JSON values for these fields. Send
      // zero when optional inputs are left blank, never an empty string.
      payload['estimated_cost'] =
          num.tryParse('${values['estimated_cost'] ?? ''}'.trim()) ?? 0;
      payload['production_impact_hours'] =
          num.tryParse('${values['production_impact_hours'] ?? ''}'.trim()) ?? 0;
      payload['personnel_affected_count'] =
          int.tryParse('${values['personnel_affected_count'] ?? ''}'.trim()) ?? 0;
      if (causes.isNotEmpty) payload['immediate_causes'] = causes.toList();
      if (draft) payload['status'] = 'draft';
      await widget.service.create(payload);
      widget.onDone();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.label, this.icon, this.active, this.onTap);
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      child: Container(
          margin: const EdgeInsets.only(right: 24),
          padding: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
              border: active
                  ? const Border(
                      bottom: BorderSide(color: Color(0xFF2563EB), width: 2))
                  : null),
          child: Row(children: [
            Icon(icon,
                size: 13, color: active ? const Color(0xFF2563EB) : null),
            const SizedBox(width: 3),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: active ? const Color(0xFF2563EB) : null))
          ])));
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon, this.color, this.width);
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: 86,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        const Spacer(),
        Row(children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 5),
          Text(value, style: TextStyle(fontSize: 18, color: color))
        ])
      ]));
}

class _RingCard extends StatelessWidget {
  const _RingCard(this.title, this.percent, this.width);
  final String title;
  final double percent;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: 175,
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        const Divider(height: 1),
        Expanded(
            child: Center(
                child: SizedBox(
                    width: 90,
                    height: 90,
                    child: CustomPaint(
                        painter: _RingPainter(percent),
                        child: Center(
                            child: Text('${percent.round()}%',
                                style: const TextStyle(fontSize: 17)))))))
      ]));
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.percent);
  final double percent;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawArc(
        rect.deflate(5),
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = const Color(0xFFF0F2F5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6);
    canvas.drawArc(
        rect.deflate(5),
        -math.pi / 2,
        math.pi * 2 * percent.clamp(0, 100) / 100,
        false,
        Paint()
          ..color = const Color(0xFF52C41A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.percent != percent;
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard(
      {required this.title, required this.values, required this.width});
  final String title;
  final Map<String, int> values;
  final double width;
  @override
  Widget build(BuildContext context) {
    final max = values.values.fold<int>(1, math.max);
    return Container(
        width: width,
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 18),
          if (values.isEmpty) const Center(child: Text('No data available')),
          for (final entry in values.entries) ...[
            Row(children: [
              Expanded(
                  child: Text(entry.key, style: const TextStyle(fontSize: 11))),
              Text('${entry.value}')
            ]),
            const SizedBox(height: 5),
            LinearProgressIndicator(
                value: entry.value / max,
                minHeight: 7,
                borderRadius: BorderRadius.circular(5),
                color: const Color(0xFF1677FF),
                backgroundColor: const Color(0xFFF0F2F5)),
            const SizedBox(height: 11)
          ]
        ]));
  }
}

class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard({required this.values});
  final Map<String, int> values;
  @override
  Widget build(BuildContext context) {
    final maxValue = values.values.fold<int>(1, math.max);
    return Container(
        height: 245,
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Monthly Trends',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const Divider(height: 22),
          Expanded(
              child: values.isEmpty
                  ? const Center(child: Text('No trend data available'))
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: values.entries.map((entry) {
                        return Expanded(
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text('${entry.value}',
                                          style: const TextStyle(fontSize: 9)),
                                      const SizedBox(height: 3),
                                      Container(
                                          height: 135 * entry.value / maxValue,
                                          decoration: const BoxDecoration(
                                              color: Color(0xFF1890FF),
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                      top:
                                                          Radius.circular(4)))),
                                      const SizedBox(height: 6),
                                      Text(entry.key,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 8))
                                    ])));
                      }).toList()))
        ]));
  }
}

class _RiskMatrixCard extends StatelessWidget {
  const _RiskMatrixCard();
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Risk Assessment Matrix',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const Divider(height: 22),
        Center(
            child: Column(children: [
          for (var impact = 5; impact >= 1; impact--)
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 24, child: Text('$impact')),
              for (var probability = 1; probability <= 5; probability++)
                Container(
                    width: 46,
                    height: 42,
                    margin: const EdgeInsets.all(2),
                    alignment: Alignment.center,
                    color: _riskColor(impact * probability),
                    child: Text('${impact * probability}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)))
            ]),
          const Padding(
              padding: EdgeInsets.only(top: 7), child: Text('Probability →'))
        ])),
        const SizedBox(height: 16),
        const Wrap(spacing: 14, runSpacing: 8, children: [
          _Legend('Low Risk (1–5)', Color(0xFF52C41A)),
          _Legend('Medium Risk (6–11)', Color(0xFFFAAD14)),
          _Legend('High Risk (12+)', Color(0xFFFF4D4F)),
        ])
      ]));

  static Color _riskColor(int score) => score >= 12
      ? const Color(0xFFFF4D4F)
      : score >= 6
          ? const Color(0xFFFAAD14)
          : const Color(0xFF52C41A);
}

class _Legend extends StatelessWidget {
  const _Legend(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, color: color),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 10))
      ]);
}

class _SummaryTable extends StatelessWidget {
  const _SummaryTable(
      {required this.title,
      required this.heading,
      required this.values,
      required this.total,
      required this.width});
  final String title;
  final String heading;
  final Map<String, int> values;
  final int total;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const Divider(height: 22),
        Row(children: [
          Expanded(
              child: Text(heading,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(width: 60, child: Text('Count')),
          const SizedBox(width: 50, child: Text('%'))
        ]),
        const Divider(),
        if (values.isEmpty)
          const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: Text('No data'))),
        for (final entry in values.entries)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(entry.key)),
                SizedBox(width: 60, child: Text('${entry.value}')),
                SizedBox(
                    width: 50,
                    child: Text(total == 0
                        ? '0%'
                        : '${(entry.value * 100 / total).toStringAsFixed(1)}%'))
              ]))
      ]));
}

class _KpiFooter extends StatelessWidget {
  const _KpiFooter({required this.data});
  final IncidentDashboardData data;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Key Performance Indicators',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const Divider(height: 22),
        Wrap(spacing: 55, runSpacing: 18, children: [
          _value('Total Incidents', '${data.total}', const Color(0xFF1890FF)),
          _value('Closure Rate', '${data.closureRate.toStringAsFixed(1)}%',
              const Color(0xFF52C41A)),
          _value(
              'Overdue Incidents', '${data.overdue}', const Color(0xFFFF4D4F)),
        ])
      ]));
  Widget _value(String label, String value, Color color) => SizedBox(
      width: 180,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 17, color: color))
      ]));
}

BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
