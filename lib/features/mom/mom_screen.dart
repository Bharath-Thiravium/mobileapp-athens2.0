import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/mom_service.dart';
import 'mom_models.dart';
import 'mom_live_screen.dart';

class MomScreen extends StatefulWidget {
  const MomScreen({super.key});
  @override
  State<MomScreen> createState() => _MomScreenState();
}

class _MomScreenState extends State<MomScreen> {
  late MomService service;
  List<Mom> meetings = const [];
  int totalCount = 0;
  int currentPage = 1;
  static const pageSize = 5;
  String searchText = '';
  String? statusFilter;
  bool loading = true;
  bool showCreateModal = false;

  @override
  void initState() {
    super.initState();
    service = MomService(context.read<AuthProvider>().api);
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final auth = context.read<AuthProvider>();
      final projectId = auth.project?.id ?? auth.user?.projectId;
      final result = await service.list(
        projectId: projectId,
        page: currentPage,
        pageSize: pageSize,
        search: searchText.isEmpty ? null : searchText,
        status: statusFilter,
      );
      setState(() {
        meetings = result.results;
        totalCount = result.total;
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minutes of Meeting'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            const Expanded(child: Text('Minutes of Meeting',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            FilledButton.icon(
                onPressed: () => setState(() => showCreateModal = true),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Add Meeting')),
          ]),
          const SizedBox(height: 16),
          _MomList(
              meetings: meetings,
              totalCount: totalCount,
              currentPage: currentPage,
              pageSize: pageSize,
              searchText: searchText,
              statusFilter: statusFilter,
              loading: loading,
              onSearchChanged: (s) {
                setState(() {
                  searchText = s;
                  currentPage = 1;
                });
                _load();
              },
              onStatusChanged: (s) {
                setState(() {
                  statusFilter = s;
                  currentPage = 1;
                });
                _load();
              },
              onPageChanged: (p) {
                setState(() => currentPage = p);
                _load();
              },
              onRefresh: _load,
              service: service),
          if (showCreateModal)
            Dialog(
              insetPadding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _MomForm(
                          service: service,
                          onCreated: () async {
                            setState(() => showCreateModal = false);
                            await _load();
                          },
                          onCancel: () => setState(() => showCreateModal = false)))),
            ),
        ]),
      ),
    );
  }
}

class _MomList extends StatelessWidget {
  const _MomList({
    required this.meetings,
    required this.totalCount,
    required this.currentPage,
    required this.pageSize,
    required this.searchText,
    required this.statusFilter,
    required this.loading,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onPageChanged,
    required this.onRefresh,
    required this.service,
  });

  final List<Mom> meetings;
  final int totalCount;
  final int currentPage;
  final int pageSize;
  final String searchText;
  final String? statusFilter;
  final bool loading;
  final Function(String) onSearchChanged;
  final Function(String?) onStatusChanged;
  final Function(int) onPageChanged;
  final VoidCallback onRefresh;
  final MomService service;

  @override
  Widget build(BuildContext context) {
    final totalPages = (totalCount / pageSize).ceil().clamp(1, 9999);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(7)),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
                width: MediaQuery.sizeOf(context).width < 380
                    ? MediaQuery.sizeOf(context).width - 64
                    : 280,
                height: 36,
                child: TextField(
                    onChanged: onSearchChanged,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                        hintText: 'Search meetings',
                        prefixIcon: const Icon(Icons.search, size: 16),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFFD9D9D9))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFF2563EB))),
                        filled: true,
                        fillColor: Colors.white))),
            SizedBox(
                width: 160, height: 36,
                child: DropdownButtonFormField<String?>(
                    initialValue: statusFilter,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF1F2937)),
                    decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFFD9D9D9))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Color(0xFF2563EB))),
                        filled: true,
                        fillColor: Colors.white),
                    items: [const DropdownMenuItem(value: null, child: Text('All Statuses')),
                      ...['scheduled', 'live', 'completed', 'cancelled']
                          .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.toUpperCase())))
                          ,
                    ].toList(),
                    onChanged: onStatusChanged)),
            SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                    onPressed: onRefresh,
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: const BorderSide(color: Color(0xFFD9D9D9)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        foregroundColor: const Color(0xFF1F2937)),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Refresh', style: TextStyle(fontSize: 13)))),
            Text('$totalCount records',
                style: const TextStyle(fontSize: 13, color: Color(0xFF8C8C8C))),
          ])),
      const SizedBox(height: 12),
      Container(
          decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(7)),
          child: loading
              ? const Padding(padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()))
              : meetings.isEmpty
                  ? const Padding(padding: EdgeInsets.all(48),
                      child: Center(child: Text('No meetings found',
                          style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: _buildTable(context, meetings)),
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: Color(0xFFF0F0F0)))),
                          child: Row(children: [
                            Text('$totalCount records',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF595959))),
                            const Spacer(),
                            IconButton(
                                onPressed: currentPage > 1 ? () => onPageChanged(currentPage - 1) : null,
                                icon: const Icon(Icons.chevron_left, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            ...List.generate(totalPages, (i) => i)
                                .where((i) => (i - (currentPage - 1)).abs() <= 2)
                                .map((i) => GestureDetector(
                                    onTap: () => onPageChanged(i + 1),
                                    child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                        width: 28, height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                            color: i + 1 == currentPage ? const Color(0xFF2563EB) : Colors.transparent,
                                            border: Border.all(
                                                color: i + 1 == currentPage ? const Color(0xFF2563EB) : const Color(0xFFD9D9D9)),
                                            borderRadius: BorderRadius.circular(4)),
                                        child: Text('${i + 1}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: i + 1 == currentPage ? Colors.white : const Color(0xFF1F2937)))))),
                            IconButton(
                                onPressed: currentPage < totalPages ? () => onPageChanged(currentPage + 1) : null,
                                icon: const Icon(Icons.chevron_right, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            const SizedBox(width: 8),
                            Text('$pageSize / page',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                          ])),
                    ])),
    ]);
  }

  Widget _buildTable(BuildContext context, List<Mom> meetings) {
    return DataTable(
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAFAFA)),
        headingRowHeight: 44,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 80,
        horizontalMargin: 12,
        columnSpacing: 14,
        dividerThickness: 1,
        headingTextStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1F2937)),
        columns: const [
          DataColumn(label: Text('Title')),
          DataColumn(label: Text('Agenda')),
          DataColumn(label: Text('Meeting Date & Time')),
          DataColumn(label: Text('Participants')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Actions')),
        ],
        rows: meetings.map((m) => DataRow(cells: [
          DataCell(Text(m.title, style: const TextStyle(fontWeight: FontWeight.w600))),
          DataCell(SizedBox(width: 150, child: Text(m.agenda.isEmpty ? '-' : m.agenda, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)))),
          DataCell(Text(_formatDate(m.meetingDatetime), style: const TextStyle(fontSize: 13))),
          DataCell(Text('${m.participantsCount > 0 ? m.participantsCount : m.participants.length}', style: const TextStyle(fontSize: 13))),
          DataCell(_statusCell(context, m)),
          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: () => _showDetails(context, m), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), textStyle: const TextStyle(fontSize: 12)), child: const Text('View')),
            TextButton(onPressed: () => _editMeeting(context, m), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), textStyle: const TextStyle(fontSize: 12)), child: const Text('Edit')),
            TextButton(onPressed: () => _deleteMeeting(context, m, onRefresh), style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), foregroundColor: const Color(0xFFEF4444), textStyle: const TextStyle(fontSize: 12)), child: const Text('Delete')),
          ])),
        ])).toList());
  }

  void _showDetails(BuildContext context, Mom mom) {
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
            title: Text(mom.title),
            content: SizedBox(
                width: 400,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _detail('Date', _formatDate(mom.meetingDatetime)),
                  _detail('Location', mom.location.isEmpty ? '—' : mom.location),
                  _detail('Department', mom.department.isEmpty ? '—' : mom.department),
                  _detail('Status', mom.status.toUpperCase()),
                  _detail('Participants', '${mom.participants.length}'),
                  _detail('Agenda', mom.agenda.isEmpty ? '—' : mom.agenda),
                ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
            ]));
  }

  Future<void> _deleteMeeting(BuildContext context, Mom mom, VoidCallback onRefresh) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
            title: const Text('Delete Meeting'),
            content: const Text('Are you sure you want to delete this meeting?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
            ])) ?? false;
    if (!confirmed) return;
    try {
      await service.delete(mom.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Meeting deleted successfully')));
        onRefresh();
      }
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _startMeeting(BuildContext context, Mom mom) async {
    try {
      await service.start(mom.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Meeting started')));
        onRefresh();
      }
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _editMeeting(BuildContext context, Mom mom) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Edit not yet implemented')));
  }

  void _goToLive(BuildContext context, Mom mom) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MomLiveScreen(momId: mom.id)));
  }

  Widget _detail(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 100, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        Expanded(child: Text(value)),
      ]));

  Widget _statusCell(BuildContext context, Mom m) {
    if (m.status == 'completed') {
      return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
              color: const Color(0xFF52C41A).withValues(alpha: 0.1),
              border: Border.all(color: const Color(0xFF52C41A).withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(4)),
          child: const Text('COMPLETED',
              style: TextStyle(fontSize: 10, color: Color(0xFF52C41A), fontWeight: FontWeight.w600)));
    }
    if (m.meetingDatetime == null) {
      return const Text('No Date Set', style: TextStyle(fontSize: 13, color: Color(0xFF999999)));
    }
    final now = DateTime.now();
    final meetingTime = m.meetingDatetime!;
    if (now.isBefore(meetingTime)) {
      final minutesUntil = meetingTime.difference(now).inMinutes;
      if (minutesUntil > 60) {
        return const Text('Scheduled', style: TextStyle(fontSize: 13, color: Color(0xFF1890FF)));
      } else {
        return Text('Starting Soon (${minutesUntil}m)',
            style: const TextStyle(fontSize: 13, color: Color(0xFFFAAD14)));
      }
    } else {
      return FilledButton(
          onPressed: () => _goToLive(context, m),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
          child: const Text('Live', style: TextStyle(fontSize: 12)));
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class _MomForm extends StatefulWidget {
  const _MomForm({required this.service, required this.onCreated, required this.onCancel});
  final MomService service;
  final VoidCallback onCreated;
  final VoidCallback onCancel;
  @override
  State<_MomForm> createState() => _MomFormState();
}

class _MomFormState extends State<_MomForm> {
  final _key = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  List<Map<String, dynamic>> _allEmployees = [];
  List<Map<String, dynamic>> participantChoices = [];
  final Set<int> selectedParticipantIds = {};
  String? selectedDepartment;
  bool saving = false;
  bool loadingParticipants = false;

  List<String> get departments => _allEmployees
      .map((e) => '${e['department'] ?? ''}')
      .where((d) => d.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  @override
  void initState() {
    super.initState();
    _c = {
      'title': TextEditingController(),
      'location': TextEditingController(),
      'agenda': TextEditingController(),
      'meetingDateTime': TextEditingController(),
    };
    _loadAllEmployees();
  }

  Future<void> _loadAllEmployees() async {
    setState(() => loadingParticipants = true);
    try {
      final api = widget.service.api;
      final raw = await api.get('/api/v1/employees/', query: {
        'company_type': 'client',
        'status': 'active',
      });
      final list = raw is List
          ? raw
          : raw is Map && raw['results'] is List
              ? raw['results'] as List
              : raw is Map && raw['data'] is List
                  ? raw['data'] as List
                  : <dynamic>[];
      final employees = list.whereType<Map>().map((e) {
        final dept = e['department'];
        return <String, dynamic>{
          'id': e['id'],
          'name': ('${e['name'] ?? e['full_name'] ?? ''}').trim(),
          'employee_code': '${e['employee_code'] ?? e['id'] ?? ''}',
          'department': dept is Map ? '${dept['name'] ?? ''}' : '${dept ?? ''}',
        };
      }).toList();
      if (mounted) setState(() {
        _allEmployees = employees;
        participantChoices = employees;
      });
    } catch (_) {
      // fallback: try workforce endpoint
      try {
        final api = widget.service.api;
        final raw = await api.get('/api/workforce/employees/participants/');
        final list = raw is List ? raw : (raw is Map ? raw['results'] ?? raw['data'] ?? [] : []);
        final employees = (list as List).whereType<Map>().map((e) => <String, dynamic>{
          'id': e['id'],
          'name': ('${e['full_name'] ?? e['name'] ?? ''}').trim(),
          'employee_code': '${e['employee_code'] ?? e['id'] ?? ''}',
          'department': '${e['department_name'] ?? e['department'] ?? ''}',
        }).toList();
        if (mounted) setState(() {
          _allEmployees = employees;
          participantChoices = employees;
        });
      } catch (_) {}
    } finally {
      if (mounted) setState(() => loadingParticipants = false);
    }
  }

  void _filterByDepartment(String? department) {
    setState(() {
      selectedDepartment = department;
      participantChoices = department == null || department.isEmpty
          ? _allEmployees
          : _allEmployees.where((e) => '${e['department']}' == department).toList();
    });
  }

  Future<void> _pickMeetingDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(minutes: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null) return;
    final value = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => _c['meetingDateTime']!.text =
        '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}');
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    setState(() => saving = true);
    try {
      await widget.service.create({
        'title': _c['title']!.text,
        'location': _c['location']!.text,
        'agenda': _c['agenda']!.text,
        'department': selectedDepartment ?? '',
        'participant_ids': selectedParticipantIds.toList(),
        'meeting_datetime': '${_c['meetingDateTime']!.text.replaceFirst(' ', 'T')}:00',
      });
      widget.onCreated();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduledBy = context.read<AuthProvider>().user?.name ?? 'Current user';
    return Form(
        key: _key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('Schedule New Meeting (MoM)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)))),
            IconButton(onPressed: widget.onCancel, icon: const Icon(Icons.close, size: 18)),
          ]),
          const SizedBox(height: 10),
          const Text('Scheduled By', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          TextFormField(
              initialValue: scheduledBy,
              readOnly: true,
              decoration: const InputDecoration(isDense: true, border: OutlineInputBorder())),
          const SizedBox(height: 12),
          const Text('* Meeting Start Time', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          TextFormField(
              controller: _c['meetingDateTime'],
              readOnly: true,
              onTap: _pickMeetingDateTime,
              decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Select future meeting date and time',
                  suffixIcon: Icon(Icons.calendar_month_outlined, size: 18),
                  border: OutlineInputBorder()),
              validator: (v) => v?.isEmpty ?? true ? 'Meeting date and time is required' : null),
          const Padding(
              padding: EdgeInsets.only(top: 3),
              child: Text('Select a future date and time (at least 1 minute ahead).',
                  style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8)))),
          const SizedBox(height: 12),
          const Text('* Meeting Title', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          TextFormField(
              controller: _c['title'],
              decoration: const InputDecoration(isDense: true, hintText: 'Enter meeting title', border: OutlineInputBorder()),
              validator: (v) => v?.trim().isEmpty ?? true ? 'Title is required' : null),
          const SizedBox(height: 12),
          const Text('* Agenda', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          TextFormField(
              controller: _c['agenda'],
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Enter meeting agenda', border: OutlineInputBorder()),
              validator: (v) => v?.trim().isEmpty ?? true ? 'Agenda is required' : null),
          const SizedBox(height: 12),
          const Text('Location', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          TextFormField(
              controller: _c['location'],
              decoration: const InputDecoration(isDense: true, hintText: 'Enter meeting location', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          const Text('Select Departments for Participants', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
              value: selectedDepartment,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true, hintText: 'Filter by department (optional)', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: null, child: Text('All Departments')),
                ...departments.map((d) => DropdownMenuItem(value: d, child: Text(d))),
              ],
              onChanged: (v) => _filterByDepartment(v)),
          const SizedBox(height: 12),
          const Text('Participants', style: TextStyle(fontSize: 11, color: Color(0xFF334155))),
          const SizedBox(height: 4),
          if (loadingParticipants)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Loading employees...', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ]))
          else if (participantChoices.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No employees found.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))))
          else
            DropdownButtonFormField<int>(
                value: null,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true, hintText: 'Search by name or employee code', border: OutlineInputBorder()),
                items: participantChoices.map((user) {
                  final id = (user['id'] as num?)?.toInt() ?? 0;
                  final name = '${user['name']}';
                  final code = '${user['employee_code']}';
                  return DropdownMenuItem(value: id, child: Text('$name ($code)', overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (id) {
                  if (id != null) setState(() => selectedParticipantIds.add(id));
                }),
          if (selectedParticipantIds.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 4, runSpacing: 4, children: selectedParticipantIds.map((id) {
                  final emp = _allEmployees.firstWhere(
                      (e) => (e['id'] as num?)?.toInt() == id,
                      orElse: () => {'name': 'ID $id'});
                  return InputChip(
                      label: Text('${emp['name']}', style: const TextStyle(fontSize: 11)),
                      onDeleted: () => setState(() => selectedParticipantIds.remove(id)));
                }).toList())),
          const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Optional: Filter participants by department.', style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8)))),
          const SizedBox(height: 20),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: saving ? null : _save,
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))),
                  child: Text(saving ? 'Scheduling...' : 'Schedule Meeting'))),
        ]));
  }
}
