import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/tbt_service.dart';
import '../../core/widgets/digital_signature.dart';

// ── Status metadata (matches web STATUS_COLORS) ────────────────────────────
const _kStatusOptions = [
  {'value': '',              'label': 'All Statuses'},
  {'value': 'draft',         'label': 'Draft'},
  {'value': 'conducted',     'label': 'Conducted'},
  {'value': 'submitted',     'label': 'Submitted'},
  {'value': 'approved',      'label': 'Approved'},
  {'value': 'completed',     'label': 'Completed'},
  {'value': 'ptw_generated', 'label': 'PTW Generated'},
  {'value': 'cancelled',     'label': 'Cancelled'},
];

Color _statusColor(String s) {
  switch (s) {
    case 'draft':         return const Color(0xFF8C8C8C);
    case 'scheduled':     return const Color(0xFF1677FF);
    case 'live':          return const Color(0xFFFA8C16);
    case 'conducted':     return const Color(0xFF13C2C2);
    case 'submitted':     return const Color(0xFF1677FF);
    case 'approved':      return const Color(0xFF52C41A);
    case 'completed':     return const Color(0xFF52C41A);
    case 'ptw_generated': return const Color(0xFF722ED1);
    case 'cancelled':     return const Color(0xFFFF4D4F);
    default:              return const Color(0xFF8C8C8C);
  }
}

String _statusLabel(String s) {
  if (s.isEmpty) return 'All Statuses';
  return s.replaceAll('_', ' ').toUpperCase();
}

bool _canEdit(String s) =>
    !['completed', 'ptw_generated', 'cancelled', 'approved'].contains(s);
bool _canComplete(String s) =>
    !['completed', 'ptw_generated', 'cancelled'].contains(s);
bool _canGeneratePtw(String s, bool hasPtw) =>
    ['completed', 'conducted', 'submitted', 'approved'].contains(s) && !hasPtw;

// ── Screen ─────────────────────────────────────────────────────────────────
class TbtScreen extends StatefulWidget {
  const TbtScreen({super.key});
  @override State<TbtScreen> createState() => _TbtScreenState();
}

class _TbtScreenState extends State<TbtScreen> {
  late final TbtService _svc;
  List<Map<String, dynamic>> rows = const [];
  List<Map<String, dynamic>> people = const [];
  bool loading = true;
  int tab = 0; // 0=dashboard 1=list 2=form
  Map<String, dynamic>? editing;

  @override
  void initState() {
    super.initState();
    _svc = TbtService(context.read<AuthProvider>().api);
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final r = await Future.wait([_svc.list(), _svc.participants()]);
      rows = r[0];
      people = r[1];
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _go(int t, {Map<String, dynamic>? edit}) =>
      setState(() { tab = t; editing = edit; });

  Future<void> _markConducted(Map<String, dynamic> r) async {
    try {
      await _svc.update(r['id'], {'status': 'conducted'});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked as Conducted')));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _generatePtw(Map<String, dynamic> r) async {
    try {
      final res = await _svc.generatePtw(r['id']);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PTW ${res['permit_number'] ?? ''} generated successfully!')));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        // ── Header ──
        Row(children: [
          const Expanded(child: Text('Tool Box Talk (TBT)',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          FilledButton.icon(
              onPressed: () => _go(2, edit: null),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
              icon: const Icon(Icons.add, size: 15),
              label: const Text('Create TBT')),
        ]),
        const SizedBox(height: 16),
        // ── Tabs ──
        if (tab < 2) ...[
          Row(children: [
            _TabBtn('Dashboard', Icons.dashboard_outlined, tab == 0, () => _go(0)),
            _TabBtn('All TBTs', Icons.list_outlined, tab == 1, () => _go(1)),
          ]),
          const Divider(height: 1),
          const SizedBox(height: 14),
        ],
        // ── Content ──
        if (tab == 0)
          _TbtDashboard(rows: rows, loading: loading)
        else if (tab == 1)
          _TbtList(
              rows: rows,
              loading: loading,
              service: _svc,
              onRefresh: _load,
              onEdit: (r) => _go(2, edit: r),
              onMarkConducted: _markConducted,
              onGeneratePtw: _generatePtw)
        else
          _TbtForm(
              key: ValueKey(editing?['id'] ?? 'new'),
              service: _svc,
              people: people,
              initialData: editing,
              onDone: () async { await _load(); _go(1); },
              onCancel: () => _go(tab == 0 ? 0 : 1)),
      ]),
    );
  }
}

// ── Tab button ─────────────────────────────────────────────────────────────
class _TabBtn extends StatelessWidget {
  const _TabBtn(this.label, this.icon, this.active, this.onTap);
  final String label;
  final IconData icon;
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
            Icon(icon, size: 13,
                color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B)),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(
                fontSize: 12,
                color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B))),
          ])));
}

// ── Dashboard ──────────────────────────────────────────────────────────────
class _TbtDashboard extends StatelessWidget {
  const _TbtDashboard({required this.rows, required this.loading});
  final List<Map<String, dynamic>> rows;
  final bool loading;

  int _count(String s) => rows.where((e) => '${e['status']}' == s).length;
  int get _attendees => rows.fold(0, (a, e) => a + ((e['attendance_count'] ?? 0) as num).toInt());
  int get _topics => rows
      .map((e) => '${e['tbt_topic'] ?? e['title'] ?? ''}')
      .where((x) => x.isNotEmpty)
      .toSet()
      .length;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Overview of all Tool Box Talk sessions.',
          style: TextStyle(color: Color(0xFF8C8C8C), fontSize: 12)),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, s) {
        final w = s.maxWidth >= 760 ? (s.maxWidth - 30) / 4 : (s.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _Metric('Total TBTs',        rows.length,           Icons.forum_outlined,         const Color(0xFF1677FF), w),
          _Metric('Completed',         _count('completed'),   Icons.check_circle_outline,   const Color(0xFF52C41A), w),
          _Metric('Pending / Draft',   _count('draft') + _count('pending'), Icons.schedule, const Color(0xFFFA8C16), w),
          _Metric('Total Attendees',   _attendees,            Icons.people_outline,         const Color(0xFF722ED1), w),
          _Metric('This Month',        rows.length,           Icons.calendar_month_outlined, const Color(0xFF13C2C2), w),
          _Metric('Topics Covered',    _topics,               Icons.topic_outlined,         const Color(0xFFEB2F96), w),
          _Metric('PTW Linked',        rows.where((e) => e['generated_ptw_id'] != null).length,
              Icons.link, const Color(0xFFFA541C), w),
          _Metric('Awaiting Approval', _count('submitted'),   Icons.approval_outlined,      const Color(0xFFFF4D4F), w),
        ]);
      }),
      const SizedBox(height: 14),
      if (rows.isNotEmpty)
        Container(
            padding: const EdgeInsets.all(14),
            decoration: _box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Recent TBTs',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const Divider(height: 16, thickness: 1),
              ...rows.take(5).map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['title'] ?? r['tbt_topic'] ?? ''}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      Text('${r['date'] ?? ''}  •  ${r['conducted_by'] ?? ''}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C))),
                    ])),
                    const SizedBox(width: 8),
                    _StatusTag('${r['status'] ?? ''}'),
                  ]))),
            ]))
      else
        Container(
            padding: const EdgeInsets.all(40),
            decoration: _box(),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.forum_outlined, size: 48, color: Color(0xFF8C8C8C)),
              SizedBox(height: 12),
              Text('No TBTs Yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text('Create your first Tool Box Talk session.',
                  style: TextStyle(color: Color(0xFF8C8C8C))),
            ])),
    ]);
  }
}

// ── All TBTs List ──────────────────────────────────────────────────────────
class _TbtList extends StatefulWidget {
  const _TbtList({
    required this.rows, required this.loading, required this.service,
    required this.onRefresh, required this.onEdit,
    required this.onMarkConducted, required this.onGeneratePtw,
  });
  final List<Map<String, dynamic>> rows;
  final bool loading;
  final TbtService service;
  final VoidCallback onRefresh;
  final void Function(Map<String, dynamic>) onEdit;
  final Future<void> Function(Map<String, dynamic>) onMarkConducted;
  final Future<void> Function(Map<String, dynamic>) onGeneratePtw;
  @override State<_TbtList> createState() => _TbtListState();
}

class _TbtListState extends State<_TbtList> {
  String search = '';
  String statusFilter = '';
  int? _generatingPtw;
  int _page = 0;
  static const _pageSize = 15;

  List<Map<String, dynamic>> get _filtered => widget.rows.where((r) {
    final q = search.toLowerCase();
    final matchSearch = q.isEmpty ||
        '${r['title'] ?? ''}'.toLowerCase().contains(q) ||
        '${r['tbt_number'] ?? ''}'.toLowerCase().contains(q) ||
        '${r['linked_permit_number'] ?? r['permit_number'] ?? ''}'.toLowerCase().contains(q) ||
        '${r['location'] ?? ''}'.toLowerCase().contains(q) ||
        '${r['conducted_by'] ?? ''}'.toLowerCase().contains(q) ||
        '${r['contractor_name'] ?? ''}'.toLowerCase().contains(q);
    final matchStatus = statusFilter.isEmpty || '${r['status']}' == statusFilter;
    return matchSearch && matchStatus;
  }).toList();

  List<Map<String, dynamic>> get _visible {
    final f = _filtered;
    final start = _page * _pageSize;
    if (start >= f.length) return f.take(_pageSize).toList();
    return f.skip(start).take(_pageSize).toList();
  }

  void _showView(Map<String, dynamic> r) {
    showDialog(context: context,
        builder: (_) => _ViewDialog(
            tbt: r,
            onEdit: (t) { Navigator.pop(context); widget.onEdit(t); }));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final paged = _visible;
    final totalPages = (filtered.length / _pageSize).ceil().clamp(1, 9999);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Toolbar ──
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: _box(),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
                width: MediaQuery.sizeOf(context).width < 380
                    ? MediaQuery.sizeOf(context).width - 64
                    : 280,
                height: 36,
                child: TextField(
                    onChanged: (s) => setState(() { search = s; _page = 0; }),
                    style: const TextStyle(fontSize: 13),
                    decoration: _searchDeco(
                        'Search by title, TBT No, permit no, conductor...'))),
            SizedBox(
                width: 160, height: 36,
                child: DropdownButtonFormField<String>(
                    initialValue: statusFilter,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF1F2937)),
                    decoration: _dropDeco(),
                    items: _kStatusOptions.map((s) => DropdownMenuItem(
                        value: s['value']!,
                        child: Text(s['label']!))).toList(),
                    onChanged: (v) => setState(() { statusFilter = v ?? ''; _page = 0; }))),
            SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                    onPressed: widget.onRefresh,
                    style: _outlinedStyle(),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Refresh', style: TextStyle(fontSize: 13)))),
            Text('${filtered.length} records',
                style: const TextStyle(fontSize: 13, color: Color(0xFF8C8C8C))),
          ])),
      const SizedBox(height: 12),
      // ── Table ──
      Container(
          decoration: _box(),
          child: widget.loading
              ? const Padding(padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()))
              : filtered.isEmpty
                  ? const Padding(padding: EdgeInsets.all(48),
                      child: Center(child: Text('No TBTs found',
                          style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(children: [
                      LayoutBuilder(builder: (_, constraints) =>
                          SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                      minWidth: constraints.maxWidth),
                                  child: _buildTable(paged)))),
                      // ── Pagination bar ──
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: Color(0xFFF0F0F0)))),
                          child: Row(children: [
                            Text('${filtered.length} records',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF595959))),
                            const Spacer(),
                            // prev
                            IconButton(
                                onPressed: _page > 0
                                    ? () => setState(() => _page--)
                                    : null,
                                icon: const Icon(Icons.chevron_left, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            // page numbers
                            ...List.generate(totalPages, (i) => i)
                                .where((i) => (i - _page).abs() <= 2)
                                .map((i) => GestureDetector(
                                    onTap: () => setState(() => _page = i),
                                    child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                        width: 28, height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                            color: i == _page
                                                ? const Color(0xFF2563EB)
                                                : Colors.transparent,
                                            border: Border.all(
                                                color: i == _page
                                                    ? const Color(0xFF2563EB)
                                                    : const Color(0xFFD9D9D9)),
                                            borderRadius: BorderRadius.circular(4)),
                                        child: Text('${i + 1}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: i == _page
                                                    ? Colors.white
                                                    : const Color(0xFF1F2937)))))),
                            // next
                            IconButton(
                                onPressed: _page < totalPages - 1
                                    ? () => setState(() => _page++)
                                    : null,
                                icon: const Icon(Icons.chevron_right, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            const SizedBox(width: 8),
                            // page size label
                            const Text('$_pageSize / page',
                                style: TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                          ])),
                    ])),
    ]);
  }

  Widget _buildTable(List<Map<String, dynamic>> v) {
    const hs = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1F2937));
    const cs = TextStyle(fontSize: 13, color: Color(0xFF1F2937));
    return DataTable(
        showCheckboxColumn: false,
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAFAFA)),
        headingRowHeight: 44,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 80,
        horizontalMargin: 12,
        columnSpacing: 14,
        dividerThickness: 1,
        headingTextStyle: hs,
        columns: const [
          DataColumn(label: Text('TBT No')),
          DataColumn(label: Text('Title / Topic')),
          DataColumn(label: Text('Permit No')),
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Conducted By')),
          DataColumn(label: Text('Attendees')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('PTW')),
          DataColumn(label: Text('Actions')),
        ],
        rows: v.map((r) {
          final status = '${r['status'] ?? ''}';
          final hasPtw = r['generated_ptw_id'] != null;
          final pno = r['linked_permit_number'] ?? r['permit_number'];
          final attendees = r['attendance_count'] ?? 0;
          final manpower = r['no_of_manpower'] ?? 0;
          return DataRow(cells: [
            // TBT No — monospace bold like web
            DataCell(Text('${r['tbt_number'] ?? '—'}',
                style: cs.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                    color: const Color(0xFF1F2937)))),
            // Title / Topic — clickable link + subtitle
            DataCell(InkWell(
                onTap: () => _showView(r),
                child: SizedBox(
                    width: 160,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${r['title'] ?? '—'}',
                          style: cs.copyWith(
                              color: const Color(0xFF1677FF),
                              fontWeight: FontWeight.w500),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      if ((r['tbt_topic'] ?? '').toString().isNotEmpty)
                        Text('${r['tbt_topic']}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C)),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                    ])))),
            // Permit No — purple tag like web
            DataCell(pno != null
                ? _PurpleTag('$pno', Icons.link)
                : const Text('—', style: TextStyle(color: Color(0xFFD9D9D9)))),
            DataCell(Text('${r['date'] ?? ''}', style: cs)),
            DataCell(SizedBox(
                width: 110,
                child: Text('${r['conducted_by'] ?? ''}',
                    style: cs, maxLines: 1, overflow: TextOverflow.ellipsis))),
            // Attendees — blue tag like web
            DataCell(_BlueTag('$attendees / $manpower')),
            DataCell(_StatusTag(status)),
            // PTW — purple tag or dash
            DataCell(hasPtw
                ? _PurpleTag('#${r['generated_ptw_id']}', null)
                : const Text('—', style: TextStyle(color: Color(0xFFD9D9D9)))),
            // Actions — icon buttons matching web
            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
              // View
              _IconBtn(Icons.visibility_outlined, const Color(0xFF1677FF),
                  'View', () => _showView(r)),
              // Edit (hidden for completed/ptw_generated/cancelled/approved)
              if (_canEdit(status))
                _IconBtn(Icons.edit_outlined, const Color(0xFF1677FF),
                    'Edit', () => widget.onEdit(r)),
              // Mark Conducted
              if (_canComplete(status))
                _IconBtn(Icons.check_circle_outline, const Color(0xFF52C41A),
                    'Mark Conducted', () async {
                  final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                          title: const Text('Mark as Conducted?'),
                          content: const Text('This will update the TBT status to Conducted.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(context, true),
                                child: const Text('Confirm')),
                          ]));
                  if (confirm == true) await widget.onMarkConducted(r);
                }),
              // Generate PTW
              if (_canGeneratePtw(status, hasPtw))
                _IconBtn(Icons.file_copy_outlined, const Color(0xFF722ED1),
                    'Generate PTW', () async {
                  final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                          title: const Text('Generate PTW from this TBT?'),
                          content: const Text(
                              'This will auto-create a PTW pre-filled with TBT data.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(context, true),
                                child: const Text('Generate')),
                          ]));
                  if (confirm == true) {
                    setState(() => _generatingPtw = r['id'] as int?);
                    await widget.onGeneratePtw(r);
                    if (mounted) setState(() => _generatingPtw = null);
                  }
                }),
              // PDF
              _IconBtn(Icons.picture_as_pdf_outlined, const Color(0xFFFA8C16),
                  'Print / PDF', () {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PDF export not available on mobile')));
              }),
            ])),
          ]);
        }).toList());
  }
}

// ── View Dialog ────────────────────────────────────────────────────────────
class _ViewDialog extends StatelessWidget {
  const _ViewDialog({required this.tbt, required this.onEdit});
  final Map<String, dynamic> tbt;
  final void Function(Map<String, dynamic>) onEdit;

  @override
  Widget build(BuildContext context) => Dialog(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${tbt['title'] ?? tbt['tbt_topic'] ?? 'TBT'}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  IconButton(onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 18)),
                ]),
                const Divider(),
                _row('TBT No',       '${tbt['tbt_number'] ?? '—'}'),
                _row('Topic',        '${tbt['tbt_topic'] ?? '—'}'),
                _row('Date',         '${tbt['date'] ?? '—'}'),
                _row('Conducted By', '${tbt['conducted_by'] ?? '—'}'),
                _row('Location',     '${tbt['location'] ?? '—'}'),
                _row('Attendees',    '${tbt['attendance_count'] ?? 0} / ${tbt['no_of_manpower'] ?? 0}'),
                _row('Status',       '${tbt['status'] ?? '—'}'),
                _row('Permit No',    '${tbt['linked_permit_number'] ?? tbt['permit_number'] ?? '—'}'),
                _row('Contractor',   '${tbt['contractor_name'] ?? '—'}'),
                const SizedBox(height: 14),
                Row(children: [
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close')),
                  const SizedBox(width: 8),
                  if (_canEdit('${tbt['status'] ?? ''}'))
                    FilledButton(
                        onPressed: () { Navigator.pop(context); onEdit(tbt); },
                        child: const Text('Edit')),
                ]),
              ]))));

  Widget _row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 100,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 11))),
      ]));
}

// ── Create / Edit Form ─────────────────────────────────────────────────────
class _TbtForm extends StatefulWidget {
  const _TbtForm({
    super.key, required this.service, required this.people,
    this.initialData, required this.onDone, required this.onCancel,
  });
  final TbtService service;
  final List<Map<String, dynamic>> people;
  final Map<String, dynamic>? initialData;
  final Future<void> Function() onDone;
  final VoidCallback onCancel;
  @override State<_TbtForm> createState() => _TbtFormState();
}

class _TbtFormState extends State<_TbtForm> {
  final _key = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late final Map<String, TextEditingController> _pts;
  late String _status;
  final Set<int> _selected = {};
  bool _saving = false;
  bool _fetching = false;
  late final DateTime _signedAt;

  static const _fieldMap = {
    'permit':     'linked_permit_number',
    'number':     'tbt_number',
    'title':      'title',
    'topic':      'tbt_topic',
    'project':    'project_name',
    'contractor': 'contractor_name',
    'activity':   'work_activity',
    'date':       'date',
    'time':       'start_time',
    'conducted':  'conducted_by',
    'manpower':   'no_of_manpower',
    'site':       'site',
    'location':   'location',
    'area':       'work_area',
    'comments':   'general_comments',
    'incharge':   'site_incharge_name',
  };

  @override
  void initState() {
    super.initState();
    _signedAt = DateTime.now();
    final d = widget.initialData ?? {};
    _status = '${d['status'] ?? 'draft'}';
    _c = {
      for (final e in _fieldMap.entries)
        e.key: TextEditingController(text: '${d[e.value] ?? ''}'),
    };
    _pts = {
      'Work Description':      TextEditingController(),
      'Hazard Identification': TextEditingController(),
      'Safety Precautions':    TextEditingController(),
      'PPE Requirements':      TextEditingController(),
    };
    final rawIds = d['user_participant_ids'];
    if (rawIds is List) {
      for (final id in rawIds) {
        final i = (id as num?)?.toInt();
        if (i != null) _selected.add(i);
      }
    }
  }

  @override
  void dispose() {
    for (final x in [..._c.values, ..._pts.values]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchPermit() async {
    final num = _c['permit']!.text.trim();
    if (num.isEmpty) return;
    setState(() => _fetching = true);
    try {
      final p = await widget.service.permit(num);
      setState(() {
        _c['project']!.text    = '${p['project_name'] ?? ''}';
        _c['contractor']!.text = '${p['contractor_name'] ?? ''}';
        _c['activity']!.text   = '${p['work_activity'] ?? ''}';
        _c['location']!.text   = '${p['location'] ?? ''}';
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _save() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final payload = {
        'title':                    _c['title']!.text,
        'tbt_topic':                _c['topic']!.text,
        'tbt_number':               _c['number']!.text,
        'date':                     _c['date']!.text,
        'start_time':               _c['time']!.text.isEmpty ? '00:00' : _c['time']!.text,
        'location':                 _c['location']!.text,
        'work_area':                _c['area']!.text,
        'conducted_by':             _c['conducted']!.text,
        'status':                   _status,
        'contractor_name':          _c['contractor']!.text,
        'project_name':             _c['project']!.text,
        'no_of_manpower':           int.tryParse(_c['manpower']!.text) ?? _selected.length,
        'general_comments':         _c['comments']!.text,
        'work_activity':            _c['activity']!.text,
        'site':                     _c['site']!.text,
        'conducted_by_signature':   _c['conducted']!.text,
        'site_incharge_name':       _c['incharge']!.text,
        'site_incharge_signature':  _c['incharge']!.text,
        'discussion_points':        _pts.entries
            .map((e) => {'type': e.key, 'description': e.value.text})
            .toList(),
        'user_participant_ids':     _selected.toList(),
      };
      final id = widget.initialData?['id'];
      if (id != null) {
        await widget.service.update(id, payload);
      } else {
        await widget.service.create(payload);
      }
      await widget.onDone();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialData != null;
    return Form(
        key: _key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(isEdit ? 'Edit TBT' : 'Create New TBT',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
          ]),
          const SizedBox(height: 16),

          // ── Link to PTW ──
          _section('🔗 Link to PTW (Optional)', [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: _field('permit', 'Permit No')),
              const SizedBox(width: 10),
              SizedBox(
                  height: 48,
                  child: OutlinedButton(
                      onPressed: _fetching ? null : _fetchPermit,
                      child: Text(_fetching ? 'Fetching...' : 'Fetch Details'))),
            ]),
          ]),

          // ── TBT Header Information ──
          _section('TBT Header Information', [
            _pair(_field('number', 'TBT No'), _req('title', 'TBT Title')),
            const SizedBox(height: 10),
            _pair(_field('topic', 'TBT Topic'),
                DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: ['draft', 'conducted', 'submitted', 'approved',
                      'completed', 'ptw_generated', 'cancelled']
                        .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(_statusLabel(s))))
                        .toList(),
                    onChanged: (v) => setState(() => _status = v!))),
            const SizedBox(height: 10),
            _pair(_field('project', 'Project Name'), _field('contractor', 'Contractor Name')),
            const SizedBox(height: 10),
            _pair(_field('activity', 'Work Activity'), _req('date', 'Date (YYYY-MM-DD)')),
            const SizedBox(height: 10),
            _pair(_field('time', 'Time (HH:mm)'), _req('conducted', 'Conducted By')),
            const SizedBox(height: 10),
            _pair(_field('manpower', 'No. of Manpower'), _req('location', 'Location')),
            const SizedBox(height: 10),
            _pair(_field('site', 'Site'), _field('area', 'Work Area')),
          ]),

          // ── Discussion Points ──
          _section('Discussion Points',
              _pts.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.key,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600,
                            color: Color(0xFF374151))),
                    const SizedBox(height: 4),
                    TextFormField(
                        controller: e.value,
                        maxLines: 2,
                        decoration: InputDecoration(hintText: 'Enter ${e.key}...')),
                  ]))).toList()),

          // ── Attendance ──
          _section('Training Attendance (${_selected.length})', [
            if (widget.people.isEmpty)
              const Text('No attendees available',
                  style: TextStyle(color: Color(0xFF8C8C8C)))
            else ...[
              Row(children: [
                TextButton(
                    onPressed: () => setState(() => _selected.addAll(
                        widget.people
                            .map((p) => (p['id'] as num?)?.toInt())
                            .whereType<int>())),
                    child: const Text('Select All')),
                TextButton(
                    onPressed: () => setState(() => _selected.clear()),
                    child: const Text('Clear')),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8,
                  children: widget.people.map((p) {
                    final id = (p['id'] as num?)?.toInt();
                    final name = '${p['name'] ?? p['full_name'] ?? p['email'] ?? id}';
                    return FilterChip(
                        label: Text(name, style: const TextStyle(fontSize: 11)),
                        selected: id != null && _selected.contains(id),
                        onSelected: id == null
                            ? null
                            : (v) => setState(
                                () => v ? _selected.add(id) : _selected.remove(id)));
                  }).toList()),
              const SizedBox(height: 6),
              Text('${_selected.length} attendee${_selected.length == 1 ? '' : 's'} selected',
                  style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
            ],
          ]),

          // ── General Comments ──
          _section('General Comments', [
            TextFormField(
                controller: _c['comments'],
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: 'Enter any general comments or observations...')),
          ]),

          // ── Signatures ──
          _section('Signatures', [
            _pair(
              _SigCard('TBT Conducted By', _c['conducted']!.text,
                  context.read<AuthProvider>().user, _signedAt),
              _SigCard('Site / Project In-Charge', _c['incharge']!.text,
                  context.read<AuthProvider>().user, _signedAt),
            ),
            const SizedBox(height: 10),
            _field('incharge', 'Site In-Charge Name'),
          ]),

          // ── Save / Cancel ──
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
            const SizedBox(width: 8),
            FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save, size: 15),
                label: Text(_saving
                    ? 'Saving...'
                    : (isEdit ? 'Update TBT' : 'Save TBT'))),
          ]),
          const SizedBox(height: 30),
        ]));
  }

  Widget _section(String title, List<Widget> body) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        const Divider(height: 16, thickness: 1),
        ...body,
      ]));

  Widget _pair(Widget a, Widget b) => LayoutBuilder(builder: (_, s) =>
      s.maxWidth >= 650
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)])
          : Column(children: [a, const SizedBox(height: 10), b]));

  Widget _field(String name, String label) => TextFormField(
      controller: _c[name], decoration: InputDecoration(labelText: label));

  Widget _req(String name, String label) => TextFormField(
      controller: _c[name],
      decoration: InputDecoration(labelText: '$label *'),
      validator: (v) =>
          v == null || v.trim().isEmpty ? '$label is required' : null);
}

// ── Signature card wrapper ─────────────────────────────────────────────────
class _SigCard extends StatelessWidget {
  const _SigCard(this.action, this.name, this.user, this.signedAt);
  final String action;
  final String name;
  final dynamic user;
  final DateTime signedAt;

  @override
  Widget build(BuildContext context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(action,
        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
    const SizedBox(height: 4),
    DigitalSignatureCard(
        user: user,
        action: action,
        signedAt: signedAt,
        signatoryName: name,
        useLoginNameWhenEmpty: false),
  ]);
}

// ── Shared small widgets ───────────────────────────────────────────────────
class _Metric extends StatelessWidget {
  const _Metric(this.title, this.value, this.icon, this.color, this.width);
  final String title;
  final int value;
  final IconData icon;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: 96,
      padding: const EdgeInsets.all(15),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const Spacer(),
        Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 5),
          Text('$value',
              style: TextStyle(
                  fontSize: 20, color: color, fontWeight: FontWeight.w700)),
        ]),
      ]));
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            border: Border.all(color: color.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(4)),
        child: Text(_statusLabel(status),
            style: TextStyle(
                fontSize: 10, color: color, fontWeight: FontWeight.w600)));
  }
}

class _PurpleTag extends StatelessWidget {
  const _PurpleTag(this.label, this.icon);
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
          color: const Color(0xFFF9F0FF),
          border: Border.all(color: const Color(0xFFD3ADF7)),
          borderRadius: BorderRadius.circular(4)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 10, color: const Color(0xFF722ED1)),
          const SizedBox(width: 3),
        ],
        Text(label,
            style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF722ED1),
                fontWeight: FontWeight.w600)),
      ]));
}

class _BlueTag extends StatelessWidget {
  const _BlueTag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
          color: const Color(0xFFE6F4FF),
          border: Border.all(color: const Color(0xFF91CAFF)),
          borderRadius: BorderRadius.circular(4)),
      child: Text(label,
          style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF1677FF),
              fontWeight: FontWeight.w600)));
}

class _IconBtn extends StatelessWidget {
  const _IconBtn(this.icon, this.color, this.tooltip, this.onTap);
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
      message: tooltip,
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(icon, size: 16, color: color))));
}

// ── Input decoration helpers ───────────────────────────────────────────────
InputDecoration _searchDeco(String hint) => InputDecoration(
    hintText: hint,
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
    fillColor: Colors.white);

InputDecoration _dropDeco() => InputDecoration(
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFD9D9D9))),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFF2563EB))),
    filled: true,
    fillColor: Colors.white);

ButtonStyle _outlinedStyle() => OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    side: const BorderSide(color: Color(0xFFD9D9D9)),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    foregroundColor: const Color(0xFF1F2937));

BoxDecoration _box() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
