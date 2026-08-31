import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/training_service.dart';

// ── Training type metadata ─────────────────────────────────────────────────
const _kTypes = [
  {'value': 'safety_training',     'label': 'Safety Training',     'color': Color(0xFFFF4D4F)},
  {'value': 'induction_training',  'label': 'Induction Training',  'color': Color(0xFF52C41A)},
  {'value': 'inspection_training', 'label': 'Inspection Training', 'color': Color(0xFF13C2C2)},
  {'value': 'ptw_training',        'label': 'PTW Training',        'color': Color(0xFFFA8C16)},
  {'value': 'toolbox_training',    'label': 'Toolbox Training',    'color': Color(0xFF1677FF)},
  {'value': 'job_training',        'label': 'Job Training',        'color': Color(0xFF722ED1)},
];

String _typeLabel(String v) {
  for (final t in _kTypes) {
    if (t['value'] == v) return t['label'] as String;
  }
  return v.replaceAll('_', ' ').split(' ')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

Color _typeColor(String v) {
  for (final t in _kTypes) {
    if (t['value'] == v) return t['color'] as Color;
  }
  return const Color(0xFF8C8C8C);
}

const _participantRequiredTypes = [
  'induction_training', 'safety_training', 'ptw_training',
  'toolbox_training', 'inspection_training',
];

// ── Screen ─────────────────────────────────────────────────────────────────
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key});
  @override State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  late final TrainingService _svc;
  List<Map<String, dynamic>> rows = const [];
  List<Map<String, dynamic>> users = const [];
  bool loading = true;
  int tab = 0; // 0=dashboard 1=list 2=form
  Map<String, dynamic>? editingTraining;

  @override
  void initState() {
    super.initState();
    _svc = TrainingService(context.read<AuthProvider>().api);
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final isAdmin = context.read<AuthProvider>().user?.role == UserRole.projectAdmin;
    try {
      rows = await _svc.trainings();
      if (isAdmin) {
        final results = await Future.wait([
          _svc.employeeParticipants().catchError((_) => <Map<String, dynamic>>[]),
          _svc.projectUsers().catchError((_) => <Map<String, dynamic>>[]),
        ]);
        users = results[0].isNotEmpty ? results[0] : results[1];
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _go(int t, {Map<String, dynamic>? editing}) =>
      setState(() { tab = t; editingTraining = editing; });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        LayoutBuilder(builder: (_, constraints) => Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                    width: constraints.maxWidth >= 430
                        ? constraints.maxWidth - 150
                        : constraints.maxWidth,
                    child: const Text('Training Management',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800))),
                FilledButton.icon(
                    onPressed: () => _go(2, editing: null),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB)),
                    icon: const Icon(Icons.add, size: 15),
                    label: const Text('New Training')),
              ],
            )),
        const SizedBox(height: 16),
        Row(children: [
          _Tab('Dashboard', Icons.dashboard_outlined, tab == 0, () => _go(0)),
          _Tab('All Trainings', Icons.list_outlined, tab == 1, () => _go(1)),
          _Tab(editingTraining != null ? 'Edit Training' : 'Create Training',
              null, tab == 2, () => _go(2, editing: null)),
        ]),
        const Divider(height: 1),
        const SizedBox(height: 14),
        _tabContent(),
      ]),
    );
  }

  Widget _tabContent() {
    if (tab == 0) {
      return _TrainingDashboard(rows: rows, loading: loading, onRefresh: _load);
    }
    if (tab == 1) {
      return _TrainingList(
          rows: rows, loading: loading, service: _svc,
          onRefresh: _load,
          onEdit: (r) => _go(2, editing: r));
    }
    return _TrainingForm(
        key: ValueKey(editingTraining?['id'] ?? 'new'),
        service: _svc, users: users,
        initialData: editingTraining,
        onSaved: () async { await _load(); _go(1); },
        onCancel: () => _go(1));
  }
}

// ── Tab widget ─────────────────────────────────────────────────────────────
class _Tab extends StatelessWidget {
  const _Tab(this.label, this.icon, this.active, this.onTap);
  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      child: Container(
          margin: const EdgeInsets.only(right: 24),
          padding: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
              border: active
                  ? const Border(bottom: BorderSide(color: Color(0xFF2563EB), width: 2))
                  : null),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 13,
                  color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B)),
              const SizedBox(width: 4),
            ],
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B))),
          ])));
}

// ── Dashboard ──────────────────────────────────────────────────────────────
class _TrainingDashboard extends StatefulWidget {
  const _TrainingDashboard({required this.rows, required this.loading, required this.onRefresh});
  final List<Map<String, dynamic>> rows;
  final bool loading;
  final VoidCallback onRefresh;
  @override State<_TrainingDashboard> createState() => _TrainingDashboardState();
}

class _TrainingDashboardState extends State<_TrainingDashboard> {
  String period = '30';
  String typeFilter = 'all';

  List<Map<String, dynamic>> get _filtered => widget.rows.where((r) {
    if (typeFilter != 'all' && '${r['training_type']}' != typeFilter) return false;
    if (period == 'all') return true;
    final raw = '${r['training_date'] ?? r['date'] ?? ''}';
    if (raw.isEmpty) return true;
    final date = DateTime.tryParse(raw);
    if (date == null) return true;
    return date.isAfter(DateTime.now().subtract(Duration(days: int.parse(period))));
  }).toList();

  int _count(String type) => _filtered.where((r) => '${r['training_type']}' == type).length;
  int get _completed => _filtered.where((r) => '${r['status']}' == 'completed').length;
  int get _upcoming => _filtered.where((r) => ['planned', 'scheduled'].contains('${r['status']}')).length;
  int get _attendees => _filtered.fold(0, (n, r) {
    final v = r['attendance_count'];
    if (v is Map) return n + ((v['total'] ?? 0) as num).toInt();
    return n + ((v ?? 0) as num).toInt();
  });

  @override
  Widget build(BuildContext context) {
    final f = _filtered;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Track inspection, job, induction, safety, and toolbox training sessions.',
          style: TextStyle(color: Color(0xFF8C8C8C), fontSize: 11)),
      const SizedBox(height: 14),
      Container(
          padding: const EdgeInsets.all(14),
          decoration: _box(),
          child: Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Period:'),
            SizedBox(width: 140, child: DropdownButtonFormField<String>(
                initialValue: period,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: const [
                  DropdownMenuItem(value: '7', child: Text('Last 7 days')),
                  DropdownMenuItem(value: '30', child: Text('Last 30 days')),
                  DropdownMenuItem(value: '90', child: Text('Last 90 days')),
                  DropdownMenuItem(value: 'all', child: Text('All time')),
                ],
                onChanged: (v) => setState(() => period = v!))),
            const Text('Type:'),
            SizedBox(width: 160, child: DropdownButtonFormField<String>(
                initialValue: typeFilter,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  const DropdownMenuItem(value: 'all', child: Text('All')),
                  ..._kTypes.map((t) => DropdownMenuItem(
                      value: t['value'] as String, child: Text(t['label'] as String))),
                ],
                onChanged: (v) => setState(() => typeFilter = v!))),
            if (typeFilter != 'all')
              TextButton(
                  onPressed: () => setState(() => typeFilter = 'all'),
                  child: const Text('Clear Filters')),
          ])),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, s) {
        final w = s.maxWidth >= 800 ? (s.maxWidth - 30) / 4 : (s.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _Metric('Total Trainings', f.length, Icons.verified_user_outlined, const Color(0xFF1890FF), w),
          _Metric('Inspection Training', _count('inspection_training'), Icons.people_outline, const Color(0xFF13C2C2), w),
          _Metric('Job Training', _count('job_training'), Icons.work_outline, const Color(0xFF722ED1), w),
          _Metric('Completed', _completed, Icons.check_circle_outline, const Color(0xFF52C41A), w),
          _Metric('Safety Training', _count('safety_training'), Icons.shield_outlined, const Color(0xFFFF4D4F), w),
          _Metric('Induction Training', _count('induction_training'), Icons.school_outlined, const Color(0xFF52C41A), w),
          _Metric('PTW Training', _count('ptw_training'), Icons.assignment_outlined, const Color(0xFFFA8C16), w),
          _Metric('Toolbox Training', _count('toolbox_training'), Icons.build_outlined, const Color(0xFF1677FF), w),
          _Metric('Upcoming', _upcoming, Icons.schedule, const Color(0xFFFAAD14), w),
          _Metric('Total Attendees', _attendees, Icons.people_outline, const Color(0xFF1890FF), w),
        ]);
      }),
      const SizedBox(height: 14),
      if (f.isNotEmpty)
        Container(
            padding: const EdgeInsets.all(14),
            decoration: _box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Recent Training Types',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const Divider(height: 16, thickness: 1),
              ...f.take(5).map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    Expanded(child: Text('${r['title'] ?? ''}')),
                    const SizedBox(width: 8),
                    _TypeTag('${r['training_type'] ?? ''}'),
                  ]))),
            ]))
      else if (!widget.loading)
        Container(
            padding: const EdgeInsets.all(40),
            decoration: _box(),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.verified_user_outlined, size: 48, color: Color(0xFF8C8C8C)),
              SizedBox(height: 12),
              Text('No Trainings Yet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text('Get started by creating your first training session.',
                  style: TextStyle(color: Color(0xFF8C8C8C))),
            ])),
    ]);
  }
}

// ── All Trainings list ─────────────────────────────────────────────────────
class _TrainingList extends StatefulWidget {
  const _TrainingList({
    required this.rows, required this.loading, required this.service,
    required this.onRefresh, required this.onEdit,
  });
  final List<Map<String, dynamic>> rows;
  final bool loading;
  final TrainingService service;
  final VoidCallback onRefresh;
  final void Function(Map<String, dynamic>) onEdit;
  @override State<_TrainingList> createState() => _TrainingListState();
}

class _TrainingListState extends State<_TrainingList> {
  String search = '';
  String typeFilter = '';

  List<Map<String, dynamic>> get _visible => widget.rows.where((r) {
    final q = search.toLowerCase();
    final matchSearch = q.isEmpty ||
        '${r['title']}'.toLowerCase().contains(q) ||
        '${r['trainer']}'.toLowerCase().contains(q) ||
        '${r['location']}'.toLowerCase().contains(q);
    final matchType = typeFilter.isEmpty || '${r['training_type']}' == typeFilter;
    return matchSearch && matchType;
  }).toList();

  void _showView(Map<String, dynamic> r) {
    showDialog(
        context: context,
        builder: (_) => _ViewDialog(
            training: r,
            onEdit: (t) { Navigator.pop(context); widget.onEdit(t); }));
  }

  void _showParticipants(Map<String, dynamic> r) {
    showDialog(
        context: context,
        builder: (_) => _ParticipantsDialog(training: r, service: widget.service));
  }

  void _showQr(Map<String, dynamic> r, {bool generate = false}) {
    showDialog(
        context: context,
        builder: (_) => _QrDialog(training: r, service: widget.service, autoGenerate: generate));
  }

  void _showAttendance(Map<String, dynamic> r) {
    showDialog(
        context: context,
        builder: (_) => _AttendanceDialog(training: r, service: widget.service));
  }

  @override
  Widget build(BuildContext context) {
    final v = _visible;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Toolbar ──
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: _box(),
          child: LayoutBuilder(builder: (_, constraints) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
            // Search
            SizedBox(
                width: constraints.maxWidth >= 650 ? 220 : constraints.maxWidth,
                height: 36,
                child: TextField(
                    onChanged: (s) => setState(() => search = s),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                        hintText: 'Search trainings',
                        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFADB5BD)),
                        prefixIcon: const Icon(Icons.search, size: 16, color: Color(0xFFADB5BD)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFFD9D9D9))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFF2563EB))),
                        filled: true,
                        fillColor: Colors.white))),
            const SizedBox(width: 10),
            // Type filter
            SizedBox(
                width: constraints.maxWidth >= 650 ? 160 : constraints.maxWidth,
                height: 36,
                child: DropdownButtonFormField<String>(
                    initialValue: typeFilter,
                    isExpanded: true,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF1F2937)),
                    decoration: InputDecoration(
                        hintText: 'Filter by type',
                        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFADB5BD)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFFD9D9D9))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFF2563EB))),
                        filled: true,
                        fillColor: Colors.white),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Filter by type')),
                      ..._kTypes.map((t) => DropdownMenuItem(
                          value: t['value'] as String,
                          child: Text(t['label'] as String))),
                    ],
                    onChanged: (v) => setState(() => typeFilter = v ?? ''))),
            const SizedBox(width: 10),
            // Refresh
            SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                    onPressed: widget.onRefresh,
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: const BorderSide(color: Color(0xFFD9D9D9)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                        foregroundColor: const Color(0xFF1F2937)),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Refresh', style: TextStyle(fontSize: 13)))),
          ]))),
      const SizedBox(height: 12),
      // ── Table card ──
      Container(
          decoration: _box(),
          child: widget.loading
              ? const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()))
              : v.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(
                          child: Text('No trainings found',
                              style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(children: [
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: _buildTable(v)),
                      // ── Pagination bar ──
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: const BoxDecoration(
                              border: Border(
                                  top: BorderSide(color: Color(0xFFF0F0F0)))),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                    '1-${v.length} of ${v.length} trainings',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF595959))),
                                const SizedBox(width: 10),
                                const Icon(Icons.chevron_left,
                                    size: 18, color: Color(0xFFBFBFBF)),
                                const SizedBox(width: 12),
                                Container(
                                    width: 32,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        border: Border.all(
                                            color: const Color(0xFF2563EB)),
                                        borderRadius:
                                            BorderRadius.circular(4)),
                                    child: const Text('1',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF2563EB),
                                        fontWeight: FontWeight.w600))),
                                const SizedBox(width: 8),
                                const Icon(Icons.chevron_right,
                                    size: 18, color: Color(0xFFBFBFBF)),
                                const SizedBox(width: 8),
                                Container(
                                    height: 28,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    decoration: BoxDecoration(
                                        border: Border.all(
                                            color: const Color(0xFFD9D9D9)),
                                        borderRadius:
                                            BorderRadius.circular(4)),
                                    alignment: Alignment.center,
                                    child: const Text('10 / page',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF595959)))),
                              ])),
                    ])),
    ]);
  }

  Widget _buildTable(List<Map<String, dynamic>> v) {
    const headerStyle = TextStyle(
        fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1F2937));
    const cellStyle = TextStyle(fontSize: 13, color: Color(0xFF1F2937));
    return DataTable(
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAFAFA)),
        headingRowHeight: 44,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 80,
        horizontalMargin: 12,
        columnSpacing: 16,
        dividerThickness: 1,
        headingTextStyle: headerStyle,
        columns: const [
          DataColumn(label: Text('Training ID')),
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('Title')),
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Trainer')),
          DataColumn(label: Text('Location')),
          DataColumn(label: Text('Attendees')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Actions')),
        ],
        rows: v.map((r) {
          final attendees = r['attendance_count'] is Map
              ? (r['attendance_count']['total'] ?? 0)
              : r['attendance_count'] ??
                  (r['attendance_records'] as List?)?.length ?? 0;
          return DataRow(cells: [
            DataCell(Text('${r['id'] ?? ''}',
                style: cellStyle.copyWith(
                    color: const Color(0xFF1890FF),
                    fontWeight: FontWeight.w500))),
            DataCell(_TypeTag('${r['training_type'] ?? ''}')),
            DataCell(Text('${r['title'] ?? ''}', style: cellStyle)),
            DataCell(Text('${r['training_date'] ?? r['date'] ?? ''}',
                style: cellStyle)),
            DataCell(Text('${r['trainer'] ?? r['conducted_by'] ?? ''}',
                style: cellStyle)),
            DataCell(Text('${r['location'] ?? ''}', style: cellStyle)),
            DataCell(Text('$attendees', style: cellStyle)),
            DataCell(_StatusTag('${r['status'] ?? ''}')),
            DataCell(SizedBox(
              width: 710,
              child: _ActionButtons(
                onView: () => _showView(r),
                onEdit: () => widget.onEdit(r),
                onParticipants: () => _showParticipants(r),
                onGenerateQr: () => _showQr(r, generate: true),
                onViewQr: () => _showQr(r),
                onAttendance: () => _showAttendance(r),
              ),
            )),
          ]);
        }).toList());
  }
}

// ── Inline action buttons ─────────────────────────────────────────────────
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.onView, required this.onEdit, required this.onParticipants,
    required this.onGenerateQr, required this.onViewQr, required this.onAttendance,
  });
  final VoidCallback onView, onEdit, onParticipants, onGenerateQr, onViewQr, onAttendance;

  @override
  Widget build(BuildContext context) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _action(Icons.visibility_outlined, 'View', onView),
        _action(Icons.edit_outlined, 'Edit', onEdit),
        _action(Icons.people_outline, 'View Participants', onParticipants),
        _action(Icons.qr_code_outlined, 'Generate QR', onGenerateQr),
        _action(Icons.qr_code_2_outlined, 'View QR', onViewQr),
        _action(Icons.bar_chart_outlined, 'Attendance', onAttendance),
      ]);

  Widget _action(IconData icon, String label, VoidCallback onPressed) =>
      TextButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 14),
          label: Text(label),
          style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1677FF),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12)));
}



// ── QR Dialog ──────────────────────────────────────────────────────────────
class _QrDialog extends StatefulWidget {
  const _QrDialog({required this.training, required this.service, this.autoGenerate = false});
  final Map<String, dynamic> training;
  final TrainingService service;
  final bool autoGenerate;
  @override State<_QrDialog> createState() => _QrDialogState();
}

class _QrDialogState extends State<_QrDialog> {
  Map<String, dynamic>? session;
  bool loading = true;
  bool generating = false;
  int validHours = 24;
  Timer? _timer;
  Duration remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _fetchSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchSession() async {
    setState(() => loading = true);
    try {
      final data = await widget.service.getQrSession(widget.training['id']);
      _setSession(data['active'] == false ? null : data);
    } catch (_) {
      _setSession(null);
    } finally {
      if (mounted) setState(() => loading = false);
      if (widget.autoGenerate && session == null) _generate();
    }
  }

  void _setSession(Map<String, dynamic>? s) {
    session = s;
    _timer?.cancel();
    if (s != null) {
      final exp = DateTime.tryParse('${s['expires_at'] ?? ''}');
      if (exp != null) {
        _startCountdown(exp);
      }
    }
  }

  void _startCountdown(DateTime exp) {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final r = exp.difference(DateTime.now());
      setState(() => remaining = r.isNegative ? Duration.zero : r);
    });
    remaining = exp.difference(DateTime.now());
    if (remaining.isNegative) remaining = Duration.zero;
  }

  Future<void> _generate() async {
    setState(() => generating = true);
    try {
      final data = await widget.service.generateQr(widget.training['id'], validHours);
      if (mounted) {
        setState(() { _setSession(data); });
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('QR generated successfully')));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  String get _countdown {
    final h = remaining.inHours.toString().padLeft(2, '0');
    final m = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  bool get _hasActive => session != null && remaining > Duration.zero;

  @override
  Widget build(BuildContext context) {
    final title = '${widget.training['title'] ?? 'Training'}';
    final token = '${session?['session_token'] ?? session?['qr_token'] ?? 'Not generated'}';
    final payload = '${session?['qr_payload'] ?? ''}';
    final qrData = payload.isNotEmpty ? payload : token;
    final attendance = widget.training['attendance_count'] is Map
        ? widget.training['attendance_count']['total'] ?? 0
        : widget.training['attendance_count'] ?? 0;
    final assignedUsers = widget.training['assigned_user_ids'] is List
        ? (widget.training['assigned_user_ids'] as List).length
        : widget.training['assigned_users_count'] ??
            widget.training['participant_count'] ??
            0;

    return Dialog(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: loading
                    ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          const Expanded(child: Text('Training QR Attendance',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                          IconButton(onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close, size: 18)),
                        ]),
                        const Divider(),
                        const SizedBox(height: 12),
                        // QR placeholder (no qrcode.flutter dep — show payload text in box)
                        Container(
                            width: 220, height: 220,
                            decoration: BoxDecoration(
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(8)),
                            alignment: Alignment.center,
                            child: _hasActive
                                ? Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: QrImageView(
                                      data: qrData,
                                      version: QrVersions.auto,
                                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                                      backgroundColor: Colors.white,
                                    ),
                                  )
                                : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Icon(Icons.qr_code_2, size: 60, color: Color(0xFFCBD5E1)),
                                    SizedBox(height: 8),
                                    Text('No active QR', style: TextStyle(color: Color(0xFF64748B))),
                                  ])),
                        const SizedBox(height: 12),
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('Session token: $token',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const SizedBox(height: 12),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                          _Stat('Expires In', _hasActive ? _countdown : 'Expired'),
                          _Stat('Assigned Users', '$assignedUsers'),
                          _Stat('Attendance', '$attendance / $assignedUsers'),
                        ]),
                        const SizedBox(height: 16),
                        // Controls
                        Row(children: [
                          SizedBox(width: 80, child: TextFormField(
                              initialValue: '$validHours',
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: 'Hours', isDense: true, suffixText: 'h'),
                              onChanged: (v) => validHours = int.tryParse(v) ?? 24)),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                              onPressed: generating ? null : _generate,
                              icon: const Icon(Icons.qr_code, size: 14),
                              label: Text(generating
                                  ? 'Generating...'
                                  : (_hasActive ? 'Regenerate QR' : 'Generate QR'))),
                        ]),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          OutlinedButton.icon(
                              onPressed: _fetchSession,
                              icon: const Icon(Icons.refresh, size: 14),
                              label: const Text('Refresh')),
                          OutlinedButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close, size: 14),
                              label: const Text('Close')),
                        ]),
                      ]))));
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
    const SizedBox(height: 2),
    Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
  ]);
}

// ── Attendance Dialog ──────────────────────────────────────────────────────
class _AttendanceDialog extends StatefulWidget {
  const _AttendanceDialog({required this.training, required this.service});
  final Map<String, dynamic> training;
  final TrainingService service;
  @override State<_AttendanceDialog> createState() => _AttendanceDialogState();
}

class _AttendanceDialogState extends State<_AttendanceDialog> {
  Map<String, dynamic>? summary;
  bool loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _fetch());
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  Future<void> _fetch() async {
    setState(() => loading = true);
    try {
      final data = await widget.service.liveAttendance(widget.training['id']);
      if (mounted) setState(() => summary = data);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = summary ?? {};
    final total = (s['total'] ?? 0) as num;
    final verified = (s['verified'] ?? 0) as num;
    final pending = (s['pending'] ?? 0) as num;
    final absent = (s['absent'] ?? 0) as num;
    final pct = (s['completion_percentage'] ?? 0) as num;
    final otpActive = s['otp_active'] == true;
    final byMethod = s['by_method'] is Map ? s['by_method'] as Map : {};

    return Dialog(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(child: Text(
                        'Attendance — ${widget.training['title'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                    IconButton(onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 18)),
                  ]),
                  const Divider(),
                  const SizedBox(height: 12),
                  if (loading)
                    const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
                  else ...[
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      _Stat('Assigned', '$total'),
                      _Stat('Verified', '$verified'),
                      _Stat('Pending', '$pending'),
                      _Stat('Absent', '$absent'),
                    ]),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                        value: total > 0 ? pct.toDouble() / 100 : 0,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('${pct.toInt()}% complete',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      const SizedBox(width: 12),
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: otpActive
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4)),
                          child: Text('OTP ${otpActive ? 'Active' : 'Inactive'}',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: otpActive
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFF64748B)))),
                    ]),
                    if (byMethod.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Align(alignment: Alignment.centerLeft,
                          child: Text('By Method',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                      const SizedBox(height: 6),
                      ...byMethod.entries.map((e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Expanded(child: Text('${e.key}'.toUpperCase(),
                                style: const TextStyle(fontSize: 11))),
                            Text('${e.value}',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ]))),
                    ],
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    OutlinedButton.icon(
                        onPressed: _fetch,
                        icon: const Icon(Icons.refresh, size: 14),
                        label: const Text('Refresh Attendance')),
                    const SizedBox(width: 8),
                    OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close')),
                  ]),
                ]))));
  }
}

// ── Participants Dialog ────────────────────────────────────────────────────
class _ParticipantsDialog extends StatefulWidget {
  const _ParticipantsDialog({required this.training, required this.service});
  final Map<String, dynamic> training;
  final TrainingService service;
  @override State<_ParticipantsDialog> createState() => _ParticipantsDialogState();
}

class _ParticipantsDialogState extends State<_ParticipantsDialog> {
  List<Map<String, dynamic>> participants = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => loading = true);
    try {
      final data = await widget.service.participants(widget.training['id']);
      if (mounted) setState(() => participants = data);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(
                      'Participants — ${widget.training['title'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  IconButton(onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 18)),
                ]),
                const Divider(),
                if (loading)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (participants.isEmpty)
                  const Expanded(child: Center(child: Text('No participants found')))
                else
                  Expanded(child: ListView.separated(
                      itemCount: participants.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final p = participants[i];
                        final name = '${p['user_name'] ?? p['name'] ?? p['email'] ?? ''}';
                        final status = '${p['status'] ?? p['attendance_status'] ?? ''}';
                        final method = '${p['verification_method'] ?? ''}';
                        return ListTile(
                            dense: true,
                            leading: CircleAvatar(radius: 16,
                                child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                                    style: const TextStyle(fontSize: 12))),
                            title: Text(name, style: const TextStyle(fontSize: 12)),
                            subtitle: method.isNotEmpty
                                ? Text(method.toUpperCase(),
                                    style: const TextStyle(fontSize: 10))
                                : null,
                            trailing: _StatusTag(status));
                      })),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight,
                    child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'))),
              ]))));
}

// ── View Dialog ────────────────────────────────────────────────────────────
class _ViewDialog extends StatelessWidget {
  const _ViewDialog({required this.training, required this.onEdit});
  final Map<String, dynamic> training;
  final void Function(Map<String, dynamic>) onEdit;

  @override
  Widget build(BuildContext context) => Dialog(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${training['title'] ?? 'Training'}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  IconButton(onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 18)),
                ]),
                const Divider(),
                _row('Type', _typeLabel('${training['training_type'] ?? ''}')),
                _row('Date', '${training['training_date'] ?? training['date'] ?? '—'}'),
                _row('Trainer', '${training['trainer'] ?? training['conducted_by'] ?? '—'}'),
                _row('Location', '${training['location'] ?? '—'}'),
                _row('Status', '${training['status'] ?? '—'}'),
                _row('Department', '${training['department'] ?? '—'}'),
                const SizedBox(height: 14),
                Row(children: [
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close')),
                  const SizedBox(width: 8),
                  FilledButton(
                      onPressed: () { Navigator.pop(context); onEdit(training); },
                      child: const Text('Edit')),
                ]),
              ]))));

  Widget _row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 90,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 11))),
      ]));
}

// ── Create / Edit Form ─────────────────────────────────────────────────────
class _TrainingForm extends StatefulWidget {
  const _TrainingForm({super.key, required this.service, required this.users,
      this.initialData, required this.onSaved, required this.onCancel});
  final TrainingService service;
  final List<Map<String, dynamic>> users;
  final Map<String, dynamic>? initialData;
  final Future<void> Function() onSaved;
  final VoidCallback onCancel;
  @override State<_TrainingForm> createState() => _TrainingFormState();
}

class _TrainingFormState extends State<_TrainingForm> {
  final _key = GlobalKey<FormState>();
  late String _type;
  late String _mode;
  late final Set<int> _selected;
  String _deptFilter = 'all';
  bool _saving = false;
  late final Map<String, TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    final d = widget.initialData ?? {};
    _type = '${d['training_type'] ?? 'inspection_training'}';
    _mode = '${d['mode'] ?? 'offline'}';
    final rawIds = d['assigned_user_ids'];
    _selected = rawIds is List ? rawIds.map((e) => (e as num).toInt()).toSet() : <int>{};
    _c = {
      for (final n in ['department', 'work_area', 'site', 'shift', 'contractor',
        'title', 'training_date', 'trainer', 'location', 'job_role', 'description'])
        n: TextEditingController(text: '${d[n] ?? ''}')
    };
  }

  @override
  void dispose() { for (final c in _c.values) {
    c.dispose();
  } super.dispose(); }

  List<Map<String, dynamic>> get _filteredUsers => _deptFilter == 'all'
      ? widget.users
      : widget.users.where((u) => '${u['department']}' == _deptFilter).toList();

  List<String> get _departments => widget.users
      .map((u) => '${u['department'] ?? ''}')
      .where((d) => d.isNotEmpty)
      .toSet().toList()..sort();

  Future<void> _save() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    if (_participantRequiredTypes.contains(_type) && _selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please assign at least one employee.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'training_type': _type, 'mode': _mode,
        'title': _c['title']!.text, 'trainer': _c['trainer']!.text,
        'location': _c['location']!.text, 'training_date': _c['training_date']!.text,
        'department': _c['department']!.text, 'work_area': _c['work_area']!.text,
        'site': _c['site']!.text, 'shift': _c['shift']!.text,
        'contractor': _c['contractor']!.text, 'description': _c['description']!.text,
        'status': 'scheduled',
        'assigned_user_ids': _selected.toList(),
        'participant_ids': _selected.toList(),
        if (_type == 'job_training') 'job_role': _c['job_role']!.text,
      };
      final id = widget.initialData?['id'];
      if (id != null) {
        await widget.service.update(id, payload);
      } else {
        await widget.service.create(payload);
      }
      await widget.onSaved();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
      key: _key,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(
              widget.initialData != null ? 'Edit Training' : 'Create Training',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
        ]),
        const SizedBox(height: 14),
        // Considering Parameters
        Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FBFF),
                border: Border.all(color: const Color(0xFFBFDBFE)),
                borderRadius: BorderRadius.circular(7)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Considering Parameters',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF2563EB))),
              const SizedBox(height: 12),
              _pair(_field('department', 'Department'), _field('work_area', 'Work Area')),
              const SizedBox(height: 10),
              _pair(_field('site', 'Site'), _field('shift', 'Shift')),
              const SizedBox(height: 10),
              _field('contractor', 'Contractor'),
            ])),
        const SizedBox(height: 14),
        _pair(
          _dropField('Training Type *', _type,
              _kTypes.map((t) => t['value'] as String).toList(),
              lbl: _typeLabel, onChange: (v) => setState(() => _type = v)),
          _dropField('Mode *', _mode, const ['offline', 'online'],
              lbl: (v) => v == 'offline'
                  ? 'Offline (Admin marks attendance)'
                  : 'Online (User self-completes)',
              onChange: (v) => setState(() => _mode = v)),
        ),
        const SizedBox(height: 10),
        _pair(_req('title', 'Training Title'), _req('training_date', 'Training Date (YYYY-MM-DD)')),
        const SizedBox(height: 10),
        _pair(_req('trainer', 'Trainer'), _req('location', 'Location')),
        const SizedBox(height: 14),
        // Participants
        Container(
            padding: const EdgeInsets.all(14),
            decoration: _box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('Training Participants',
                    style: TextStyle(fontWeight: FontWeight.w700))),
                TextButton(
                    onPressed: () => setState(() => _selected.addAll(
                        _filteredUsers.map((u) => (u['id'] as num).toInt()))),
                    child: const Text('Select All')),
                TextButton(
                    onPressed: () => setState(() => _selected.clear()),
                    child: const Text('Clear')),
              ]),
              const Divider(),
              Row(children: [
                const Text('Department: ', style: TextStyle(fontSize: 11)),
                const SizedBox(width: 8),
                SizedBox(width: 180, child: DropdownButtonFormField<String>(
                    initialValue: _deptFilter,
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('All Departments')),
                      ..._departments.map((d) => DropdownMenuItem(value: d, child: Text(d))),
                    ],
                    onChanged: (v) => setState(() => _deptFilter = v ?? 'all'))),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: _filteredUsers.map((u) {
                final id = (u['id'] as num?)?.toInt();
                final name = '${u['name'] ?? u['full_name'] ?? u['email'] ?? id}';
                final dept = '${u['department'] ?? ''}';
                return FilterChip(
                    label: Text('$name${dept.isNotEmpty ? ' · $dept' : ''}',
                        style: const TextStyle(fontSize: 11)),
                    selected: id != null && _selected.contains(id),
                    onSelected: id == null
                        ? null
                        : (v) => setState(() => v ? _selected.add(id) : _selected.remove(id)));
              }).toList()),
              const SizedBox(height: 8),
              if (_selected.isNotEmpty) ...[
                Wrap(spacing: 6, runSpacing: 6, children: [
                  ...widget.users
                      .where((u) => _selected.contains((u['id'] as num?)?.toInt()))
                      .take(12)
                      .map((u) => Chip(
                          avatar: const CircleAvatar(radius: 9,
                              child: Icon(Icons.person, size: 12)),
                          label: Text('${u['name'] ?? u['email'] ?? ''}',
                              style: const TextStyle(fontSize: 10)),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)),
                  if (_selected.length > 12)
                    Text('+${_selected.length - 12} more',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                ]),
                const SizedBox(height: 6),
              ],
              Text('${_selected.length} employee${_selected.length == 1 ? '' : 's'} selected',
                  style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
            ])),
        const SizedBox(height: 14),
        if (_type == 'job_training') ...[
          _req('job_role', 'Job Role'),
          const SizedBox(height: 10),
        ],
        TextFormField(
            controller: _c['description'],
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 18),
        Row(children: [
          FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving
                  ? 'Saving...'
                  : (widget.initialData != null ? 'Update Training' : 'Create Training'))),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
        ]),
        const SizedBox(height: 30),
      ]));

  Widget _pair(Widget a, Widget b) => LayoutBuilder(builder: (_, s) =>
      s.maxWidth >= 650
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)])
          : Column(children: [a, const SizedBox(height: 10), b]));

  Widget _field(String name, String label) => TextFormField(
      controller: _c[name], decoration: InputDecoration(labelText: label));

  Widget _req(String name, String label) {
    if (name == 'training_date') {
      return TextFormField(
        controller: _c[name],
        readOnly: true,
        onTap: () async {
          final current = DateTime.tryParse(_c[name]!.text) ?? DateTime.now();
          final selected = await showDatePicker(
            context: context,
            initialDate: current,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (selected != null && mounted) {
            setState(() => _c[name]!.text =
                '${selected.year}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}');
          }
        },
        decoration: InputDecoration(
          labelText: '$label *',
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        validator: (v) => v == null || v.trim().isEmpty ? '$label is required' : null,
      );
    }
    return TextFormField(
      controller: _c[name],
      decoration: InputDecoration(labelText: '$label *'),
      validator: (v) => v == null || v.trim().isEmpty ? '$label is required' : null,
    );
  }

  Widget _dropField(String label, String value, List<String> options,
      {required String Function(String) lbl, required void Function(String) onChange}) =>
      DropdownButtonFormField<String>(
          key: ValueKey('$label-$value'),
          initialValue: options.contains(value) ? value : options.first,
          decoration: InputDecoration(labelText: label),
          items: options.map((v) => DropdownMenuItem(value: v, child: Text(lbl(v)))).toList(),
          onChanged: (v) { if (v != null) onChange(v); });
}

// ── Shared small widgets ───────────────────────────────────────────────────
class _TypeTag extends StatelessWidget {
  const _TypeTag(this.type);
  final String type;
  @override
  Widget build(BuildContext context) {
    final color = _typeColor(type);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(4)),
        child: Text(_typeLabel(type),
            style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)));
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final color = status == 'completed'
        ? const Color(0xFF52C41A)
        : status == 'cancelled'
            ? const Color(0xFFFF4D4F)
            : const Color(0xFF1677FF);
    final label = {'planned': 'Planned', 'completed': 'Completed',
        'cancelled': 'Cancelled', 'scheduled': 'Scheduled'}[status] ?? status;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(fontSize: 10, color: color)));
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.title, this.value, this.icon, this.color, this.width);
  final String title;
  final int value;
  final IconData icon;
  final Color color;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
      width: width, height: 92,
      padding: const EdgeInsets.all(15),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const Spacer(),
        Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 5),
          Text('$value', style: TextStyle(fontSize: 19, color: color)),
        ]),
      ]));
}

BoxDecoration _box() => BoxDecoration(
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
