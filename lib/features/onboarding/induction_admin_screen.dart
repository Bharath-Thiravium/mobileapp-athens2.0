import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/induction_service.dart';

class InductionAdminScreen extends StatefulWidget {
  const InductionAdminScreen({super.key});
  @override
  State<InductionAdminScreen> createState() => _InductionAdminScreenState();
}

class _InductionAdminScreenState extends State<InductionAdminScreen> {
  late final InductionService _svc;
  List<Map<String, dynamic>> _programs = [];
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  int _tab = 0; // 0=list, 1=create

  @override
  void initState() {
    super.initState();
    _svc = InductionService(context.read<AuthProvider>().api);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([_svc.programs(), _svc.projectUsers()]);
      if (mounted) {
        setState(() {
          _programs = results[0];
          _users = results[1];
        });
      }
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Row(children: [
          const Expanded(
            child: Text('Induction Programs',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          FilledButton.icon(
            onPressed: () => setState(() => _tab = 1),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
            icon: const Icon(Icons.add, size: 15),
            label: const Text('New Program'),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _TabBtn('Programs', Icons.list_outlined, _tab == 0, () => setState(() => _tab = 0)),
          _TabBtn('Create Program', Icons.add_circle_outline, _tab == 1, () => setState(() => _tab = 1)),
        ]),
        const Divider(height: 1),
        const SizedBox(height: 14),
        if (_tab == 0)
          _ProgramList(
            programs: _programs,
            loading: _loading,
            service: _svc,
            onRefresh: _load,
            onEdit: (p) => setState(() => _tab = 1),
          )
        else
          _ProgramForm(
            key: const ValueKey('create'),
            service: _svc,
            users: _users,
            onSaved: () async { await _load(); setState(() => _tab = 0); },
            onCancel: () => setState(() => _tab = 0),
          ),
      ]),
    );
  }
}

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
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: active ? const Color(0xFF2563EB) : const Color(0xFF64748B))),
          ])));
}

// ── Program list ───────────────────────────────────────────────────────────
class _ProgramList extends StatelessWidget {
  const _ProgramList({
    required this.programs,
    required this.loading,
    required this.service,
    required this.onRefresh,
    required this.onEdit,
  });
  final List<Map<String, dynamic>> programs;
  final bool loading;
  final InductionService service;
  final VoidCallback onRefresh;
  final void Function(Map<String, dynamic>) onEdit;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    if (programs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: _box(),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.school_outlined, size: 48, color: Color(0xFF94A3B8)),
          SizedBox(height: 12),
          Text('No Induction Programs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          SizedBox(height: 6),
          Text('Create your first induction program to onboard new employees.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF94A3B8))),
        ]),
      );
    }
    return Column(
      children: programs.map((p) => _ProgramCard(
        program: p,
        service: service,
        onRefresh: onRefresh,
        onEdit: onEdit,
      )).toList(),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({
    required this.program,
    required this.service,
    required this.onRefresh,
    required this.onEdit,
  });
  final Map<String, dynamic> program;
  final InductionService service;
  final VoidCallback onRefresh;
  final void Function(Map<String, dynamic>) onEdit;

  @override
  Widget build(BuildContext context) {
    final title = '${program['title'] ?? 'Induction Program'}';
    final trainer = '${program['trainer'] ?? program['conducted_by'] ?? '—'}';
    final date = '${program['training_date'] ?? program['date'] ?? '—'}';
    final location = '${program['location'] ?? '—'}';
    final status = '${program['status'] ?? 'scheduled'}';
    final attendees = program['attendance_count'] is Map
        ? (program['attendance_count']['total'] ?? 0)
        : program['attendance_count'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.school_outlined, color: Color(0xFF2563EB), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            Text('$trainer · $date', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ])),
          _StatusBadge(status),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 20, runSpacing: 8, children: [
          _info(Icons.location_on_outlined, 'Location', location),
          _info(Icons.people_outline, 'Attendees', '$attendees'),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _actionBtn(Icons.qr_code_outlined, 'Generate QR', const Color(0xFF2563EB),
              () => _showQr(context)),
          _actionBtn(Icons.people_outline, 'Participants', const Color(0xFF7C3AED),
              () => _showParticipants(context)),
          _actionBtn(Icons.edit_outlined, 'Edit', const Color(0xFF64748B),
              () => onEdit(program)),
        ]),
      ]),
    );
  }

  Widget _info(IconData icon, String label, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: const Color(0xFF64748B)),
      const SizedBox(width: 4),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
      ]),
    ],
  );

  Widget _actionBtn(IconData icon, String label, Color color, VoidCallback onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 13, color: color),
        label: Text(label, style: TextStyle(fontSize: 11, color: color)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color.withValues(alpha: 0.4)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );

  void _showQr(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _QrDialog(program: program, service: service),
    );
  }

  void _showParticipants(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _ParticipantsDialog(program: program, service: service),
    );
  }
}

// ── QR Dialog ──────────────────────────────────────────────────────────────
class _QrDialog extends StatefulWidget {
  const _QrDialog({required this.program, required this.service});
  final Map<String, dynamic> program;
  final InductionService service;
  @override
  State<_QrDialog> createState() => _QrDialogState();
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
    _fetch();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => loading = true);
    try {
      final data = await widget.service.qrSession(widget.program['id']);
      _setSession(data['active'] == false ? null : data);
    } catch (_) {
      _setSession(null);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _setSession(Map<String, dynamic>? s) {
    session = s;
    _timer?.cancel();
    if (s != null) {
      final exp = DateTime.tryParse('${s['expires_at'] ?? ''}');
      if (exp != null) _startCountdown(exp);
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
      final data = await widget.service.generateQr(widget.program['id'], validHours);
      if (mounted) setState(() => _setSession(data));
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
    final title = '${widget.program['title'] ?? 'Induction Program'}';
    final token = '${session?['session_token'] ?? session?['qr_token'] ?? 'Not generated'}';
    final payload = '${session?['qr_payload'] ?? ''}';
    final qrData = payload.isNotEmpty ? payload : token;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: loading
              ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    const Expanded(child: Text('Induction QR Attendance',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                    IconButton(onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 18)),
                  ]),
                  const Divider(),
                  const SizedBox(height: 12),
                  Container(
                    width: 200, height: 200,
                    decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(8)),
                    alignment: Alignment.center,
                    child: _hasActive
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: QrImageView(
                              data: qrData,
                              version: QrVersions.auto,
                              backgroundColor: Colors.white,
                            ))
                        : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.qr_code_2, size: 60, color: Color(0xFFCBD5E1)),
                            SizedBox(height: 8),
                            Text('No active QR', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                          ]),
                  ),
                  const SizedBox(height: 12),
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Token: $token',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    _Stat('Expires In', _hasActive ? _countdown : 'Expired'),
                    _Stat('Valid Hours', '$validHours h'),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    SizedBox(
                      width: 80,
                      child: TextFormField(
                        initialValue: '$validHours',
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Hours', isDense: true, suffixText: 'h'),
                        onChanged: (v) => validHours = int.tryParse(v) ?? 24,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: generating ? null : _generate,
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
                      icon: const Icon(Icons.qr_code, size: 14),
                      label: Text(generating
                          ? 'Generating...'
                          : (_hasActive ? 'Regenerate QR' : 'Generate QR')),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    OutlinedButton.icon(
                        onPressed: _fetch,
                        icon: const Icon(Icons.refresh, size: 14),
                        label: const Text('Refresh')),
                    OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close')),
                  ]),
                ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
    const SizedBox(height: 2),
    Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
  ]);
}

// ── Participants Dialog ────────────────────────────────────────────────────
class _ParticipantsDialog extends StatefulWidget {
  const _ParticipantsDialog({required this.program, required this.service});
  final Map<String, dynamic> program;
  final InductionService service;
  @override
  State<_ParticipantsDialog> createState() => _ParticipantsDialogState();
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
      final data = await widget.service.participants(widget.program['id']);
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
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 500),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(
                      'Participants — ${widget.program['title'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  IconButton(onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 18)),
                ]),
                const Divider(),
                if (loading)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (participants.isEmpty)
                  const Expanded(child: Center(child: Text('No participants yet')))
                else
                  Expanded(child: ListView.separated(
                      itemCount: participants.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final p = participants[i];
                        final name = '${p['user_name'] ?? p['name'] ?? p['email'] ?? ''}';
                        final status = '${p['status'] ?? p['attendance_status'] ?? ''}';
                        return ListTile(
                            dense: true,
                            leading: CircleAvatar(radius: 16,
                                child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                                    style: const TextStyle(fontSize: 12))),
                            title: Text(name, style: const TextStyle(fontSize: 12)),
                            trailing: _StatusBadge(status));
                      })),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight,
                    child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'))),
              ]))));
}

// ── Create Program Form ────────────────────────────────────────────────────
class _ProgramForm extends StatefulWidget {
  const _ProgramForm({
    super.key,
    required this.service,
    required this.users,
    required this.onSaved,
    required this.onCancel,
  });
  final InductionService service;
  final List<Map<String, dynamic>> users;
  final Future<void> Function() onSaved;
  final VoidCallback onCancel;
  @override
  State<_ProgramForm> createState() => _ProgramFormState();
}

class _ProgramFormState extends State<_ProgramForm> {
  final _key = GlobalKey<FormState>();
  final Set<int> _selected = {};
  bool _saving = false;
  late final Map<String, TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    _c = {
      for (final n in ['title', 'trainer', 'location', 'training_date', 'description', 'department'])
        n: TextEditingController()
    };
  }

  @override
  void dispose() {
    for (final c in _c.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await widget.service.create({
        'title': _c['title']!.text,
        'trainer': _c['trainer']!.text,
        'location': _c['location']!.text,
        'training_date': _c['training_date']!.text,
        'description': _c['description']!.text,
        'department': _c['department']!.text,
        'training_type': 'induction_training',
        'status': 'scheduled',
        'assigned_user_ids': _selected.toList(),
      });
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
          const Expanded(child: Text('Create Induction Program',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
        ]),
        const SizedBox(height: 16),
        _req('title', 'Program Title'),
        const SizedBox(height: 10),
        _pair(_req('trainer', 'Trainer / Conducted By'), _dateField()),
        const SizedBox(height: 10),
        _pair(_field('location', 'Location'), _field('department', 'Department')),
        const SizedBox(height: 10),
        TextFormField(
            controller: _c['description'],
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 16),
        // Participants
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('Assign Employees',
                  style: TextStyle(fontWeight: FontWeight.w700))),
              TextButton(
                  onPressed: () => setState(() => _selected.addAll(
                      widget.users.map((u) => (u['id'] as num).toInt()))),
                  child: const Text('Select All')),
              TextButton(
                  onPressed: () => setState(() => _selected.clear()),
                  child: const Text('Clear')),
            ]),
            const Divider(),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: widget.users.map((u) {
              final id = (u['id'] as num?)?.toInt();
              final name = '${u['name'] ?? u['email'] ?? id}';
              final dept = '${u['department'] ?? ''}';
              return FilterChip(
                  label: Text('$name${dept.isNotEmpty ? ' · $dept' : ''}',
                      style: const TextStyle(fontSize: 11)),
                  selected: id != null && _selected.contains(id),
                  onSelected: id == null
                      ? null
                      : (v) => setState(() => v ? _selected.add(id) : _selected.remove(id)));
            }).toList()),
            const SizedBox(height: 6),
            Text('${_selected.length} employee${_selected.length == 1 ? '' : 's'} selected',
                style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
              child: Text(_saving ? 'Creating...' : 'Create Program')),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: widget.onCancel, child: const Text('Cancel')),
        ]),
        const SizedBox(height: 30),
      ]));

  Widget _pair(Widget a, Widget b) => LayoutBuilder(builder: (_, s) =>
      s.maxWidth >= 600
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)])
          : Column(children: [a, const SizedBox(height: 10), b]));

  Widget _field(String name, String label) => TextFormField(
      controller: _c[name], decoration: InputDecoration(labelText: label));

  Widget _req(String name, String label) => TextFormField(
      controller: _c[name],
      decoration: InputDecoration(labelText: '$label *'),
      validator: (v) => v == null || v.trim().isEmpty ? '$label is required' : null);

  Widget _dateField() => TextFormField(
      controller: _c['training_date'],
      readOnly: true,
      onTap: () async {
        final selected = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (selected != null && mounted) {
          _c['training_date']!.text =
              '${selected.year}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
        }
      },
      decoration: const InputDecoration(
        labelText: 'Training Date *',
        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
      ),
      validator: (v) => v == null || v.trim().isEmpty ? 'Training Date is required' : null);
}

// ── Status badge ───────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = status == 'completed'
        ? const Color(0xFF16A34A)
        : status == 'cancelled'
            ? const Color(0xFFDC2626)
            : const Color(0xFF2563EB);
    final bg = status == 'completed'
        ? const Color(0xFFDCFCE7)
        : status == 'cancelled'
            ? const Color(0xFFFEE2E2)
            : const Color(0xFFEFF6FF);
    final label = {
      'scheduled': 'Scheduled',
      'completed': 'Completed',
      'cancelled': 'Cancelled',
      'planned': 'Planned',
    }[status] ?? status;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

BoxDecoration _box() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(10));
