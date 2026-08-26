import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/mom_service.dart';
import 'mom_models.dart';

class MomLiveScreen extends StatefulWidget {
  const MomLiveScreen({required this.momId, super.key});
  final int momId;
  @override
  State<MomLiveScreen> createState() => _MomLiveScreenState();
}

class _MomLiveScreenState extends State<MomLiveScreen> {
  late MomService service;
  Mom? momLiveData;
  bool loading = true;
  bool submitting = false;
  List<PointItem> pointsList = [];
  List<Participant> availableUsers = [];
  List<Participant> allAdminUsers = [];
  List<Participant> filteredAdminUsers = [];
  String responsibleSearchText = '';
  bool loadingAdminUsers = false;
  Set<int> selectedUserIds = {};

  final newPointController = TextEditingController();
  DateTime? newDueDate;
  int? newResponsibleId;

  @override
  void initState() {
    super.initState();
    service = MomService(context.read<AuthProvider>().api);
    _load();
    _loadAllAdminUsers();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final mom = await service.getLive(widget.momId);
      setState(() {
        momLiveData = mom;
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadAllAdminUsers() async {
    setState(() => loadingAdminUsers = true);
    try {
      final response = await service.api.get('/api/workforce/employees/participants/');
      final raw = response is List ? response : (response is Map ? response['results'] ?? [] : []);
      final users = (raw as List)
          .map((u) => Participant(
            id: (u['id'] as num).toInt(),
            userId: (u['id'] as num).toInt(),
            momId: widget.momId,
            status: 'pending',
            user: User(
              id: (u['id'] as num).toInt(),
              name: u['full_name'] ?? u['name'] ?? u['username'] ?? '',
              email: u['email'] ?? '',
              username: u['username'] ?? '',
            ),
          ))
          .toList();
      final loggedInUserId = context.read<AuthProvider>().user?.id;
      final filtered = users.where((u) => u.userId != loggedInUserId).toList();
      setState(() {
        allAdminUsers = filtered;
        filteredAdminUsers = filtered;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not load user list')));
    } finally {
      if (mounted) setState(() => loadingAdminUsers = false);
    }
  }

  void _handleResponsibleSearch(String text) {
    setState(() {
      responsibleSearchText = text;
      if (text.isEmpty) {
        filteredAdminUsers = allAdminUsers;
      } else {
        final query = text.toLowerCase();
        filteredAdminUsers = allAdminUsers
            .where((u) =>
                (u.user?.name ?? '').toLowerCase().contains(query) ||
                (u.user?.email ?? '').toLowerCase().contains(query) ||
                (u.user?.username ?? '').toLowerCase().contains(query))
            .toList();
      }
    });
  }

  Future<void> _handleAddPoint() async {
    if (newPointController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a point')));
      return;
    }
    if (newDueDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a due date')));
      return;
    }
    if (newResponsibleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a responsible person')));
      return;
    }
    final responsible = allAdminUsers.firstWhere((p) => p.userId == newResponsibleId, orElse: () => const Participant(id: 0, userId: 0, momId: 0, status: '', user: null));
    if (responsible.userId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selected person is invalid')));
      return;
    }
    setState(() {
      pointsList.add(PointItem(
        id: DateTime.now().millisecondsSinceEpoch,
        point: newPointController.text.trim(),
        dueDate: newDueDate!,
        responsibleId: newResponsibleId!,
        responsibleName: responsible.user?.name ?? responsible.user?.username ?? 'Unknown',
      ));
      newPointController.clear();
      newDueDate = null;
      newResponsibleId = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Task assigned to ${responsible.user?.name}')));
  }

  Future<void> _handleAddParticipants() async {
    if (selectedUserIds.isEmpty) return;
    try {
      await service.addParticipants(widget.momId, selectedUserIds.toList());
      await _load();
      if (mounted) {
        Navigator.of(context).pop();
        setState(() => selectedUserIds.clear());
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Participants added successfully')));
      }
    } on ApiException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _handleCompleteMeeting() async {
    if (momLiveData == null) return;
    setState(() => submitting = true);
    try {
      final now = DateTime.now();
      final startTime = momLiveData!.meetingDatetime ?? now;
      final durationMinutes = now.difference(startTime).inMinutes;

      await service.updateLiveAttendance(
        widget.momId,
        pointsToDiscuss: pointsList.map((p) => p.point).join('\n'),
        attendance: momLiveData!.participants
            .map((p) => {'id': p.userId, 'attended': p.status == 'accepted'})
            .toList(),
      );

      await service.complete(
        widget.momId,
        completedAt: now.toIso8601String(),
        durationMinutes: durationMinutes,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Meeting marked as completed')));
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _handleSaveChanges() async {
    if (momLiveData == null) return;
    setState(() => submitting = true);
    try {
      await service.updateLiveAttendance(
        widget.momId,
        pointsToDiscuss: pointsList.map((point) => point.point).join('\n'),
        attendance: momLiveData!.participants
            .map((participant) => {'id': participant.userId, 'attended': participant.status == 'accepted'})
            .toList(),
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Live meeting changes saved.')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  void dispose() {
    newPointController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Live Meeting')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (momLiveData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Live Meeting')),
        body: const Center(child: Text('Meeting not found')),
      );
    }

    final acceptedParticipants = momLiveData!.participants.where((p) => p.status == 'accepted').toList();
    final noResponseParticipants = momLiveData!.participants
        .where((p) => p.status == 'pending' || p.status == 'noresponse' || p.status == 'rejected')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Live: ${momLiveData!.title}'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          const Text('Home  /  MOM  /  Live Meeting', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          const SizedBox(height: 7),
          Text('Live Meeting: ${momLiveData!.title}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F2A55))),
          const SizedBox(height: 3),
          const Text('Conducting live meeting session', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: _cardBox(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Text('Live Meeting: ${momLiveData!.title}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55)))),
            const SizedBox(height: 9),
            _infoLine('Agenda', momLiveData!.agenda.isEmpty ? 'No agenda provided' : momLiveData!.agenda),
            _infoLine('Meeting Date & Time', _formatDateTime(momLiveData!.meetingDatetime)),
          ])),
          const SizedBox(height: 12),
          _buildWorkflowSummary(),
          _buildParticipantSection('Accepted Participants', acceptedParticipants),
          const SizedBox(height: 20),
          _buildParticipantSection('No Response (${noResponseParticipants.length})', noResponseParticipants),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _showAddParticipantDialog,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 15),
            label: const Text('Add Participant'),
            style: OutlinedButton.styleFrom(textStyle: const TextStyle(fontSize: 10)),
          ),
          const SizedBox(height: 12),
          _buildPointsSection(),
          const SizedBox(height: 12),
          _buildParticipantsTable(),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: submitting ? null : _handleSaveChanges, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB), minimumSize: const Size(0, 34)), child: Text(submitting ? 'Saving...' : 'Save Changes'))),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: submitting ? null : _handleCompleteMeeting,
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF4D4F), minimumSize: const Size(double.infinity, 34)),
            child: Text(submitting ? 'Completing...' : 'Complete Meeting'),
          ),
        ]),
      ),
    );
  }

  Widget _buildParticipantSection(String title, List<ParticipantResponse> participants) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: participants.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('No participants', style: TextStyle(color: Color(0xFF8C8C8C)))))
            : Column(
                children: participants
                    .map((p) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p.user?.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(p.user?.email ?? '', style: const TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                            ]),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                momLiveData = momLiveData!.copyWith(
                                  participants: momLiveData!.participants
                                      .where((x) => x.userId != p.userId)
                                      .toList(),
                                );
                              });
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text('${p.user?.name} removed')));
                            },
                            child: const Text('Remove', style: TextStyle(color: Color(0xFFFF4D4F))),
                          ),
                        ]),
                    ))
                    .toList(),
              ),
      ),
    ]);
  }

  Widget _buildWorkflowSummary() {
    final participants = momLiveData!.participants;
    final accepted = participants.where((participant) => participant.status == 'accepted').length;
    final pending = participants.length - accepted;
    final rate = participants.isEmpty ? 0 : (accepted * 100 ~/ participants.length);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardBox(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Meeting Workflow Summary', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F2A55))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _workflowMetric('Accepted', accepted, Icons.check_circle_outline, const Color(0xFFF0FDF4), const Color(0xFF52C41A)),
          _workflowMetric('No Response', pending, Icons.schedule_outlined, const Color(0xFFFFFBEB), const Color(0xFFF59E0B)),
          _workflowMetric('Total Invited', participants.length, Icons.groups_outlined, const Color(0xFFEFF6FF), const Color(0xFF2563EB)),
        ]),
        const SizedBox(height: 10),
        Row(children: [const Text('Response Progress', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))), const Spacer(), Text('$rate% accepted', style: const TextStyle(fontSize: 10, color: Color(0xFF0F2A55)))]),
        const SizedBox(height: 5),
        LinearProgressIndicator(value: rate / 100, minHeight: 6, color: rate >= 70 ? const Color(0xFF52C41A) : const Color(0xFFF59E0B), backgroundColor: const Color(0xFFF1F5F9)),
      ]),
    );
  }

  Widget _workflowMetric(String label, int value, IconData icon, Color bg, Color color) => SizedBox(
      width: 150,
      child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
          child: Column(children: [Icon(icon, size: 16, color: color), const SizedBox(height: 3), Text('$value', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)), Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B)))])));

  Widget _buildPointsSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Add Point to Discuss', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      TextField(
        controller: newPointController,
        maxLines: 2,
        decoration: InputDecoration(
          hintText: 'Enter point to discuss',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      const SizedBox(height: 8),
      GestureDetector(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime.now(),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          );
          if (picked != null) setState(() => newDueDate = picked);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD9D9D9)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            newDueDate == null ? 'Select due date' : _formatDate(newDueDate!),
            style: TextStyle(color: newDueDate == null ? const Color(0xFF8C8C8C) : Colors.black),
          ),
        ),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<int>(
        initialValue: newResponsibleId,
        decoration: InputDecoration(
          hintText: 'Select responsible person',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        ),
        items: filteredAdminUsers
            .map((u) => DropdownMenuItem(
              value: u.userId,
              child: Text(u.user?.name ?? u.user?.username ?? 'Unknown'),
            ))
            .toList(),
        onChanged: (v) => setState(() => newResponsibleId = v),
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _handleAddPoint,
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
        child: const Text('Add'),
      ),
      const SizedBox(height: 16),
      if (pointsList.isNotEmpty)
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            children: pointsList
                .map((p) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.point, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('Due: ${_formatDate(p.dueDate)} • ${p.responsibleName}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                        ]),
                      ),
                      TextButton(
                        onPressed: () => setState(() => pointsList.removeWhere((x) => x.id == p.id)),
                        child: const Text('Delete', style: TextStyle(color: Color(0xFFFF4D4F))),
                      ),
                    ]),
                ))
                .toList(),
          ),
        ),
    ]);
  }

  Widget _buildParticipantsTable() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Participants', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAFAFA)),
            headingRowHeight: 40,
            dataRowMinHeight: 48,
            horizontalMargin: 12,
            columnSpacing: 12,
            columns: const [
              DataColumn(label: Text('Sl No', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
              DataColumn(label: Text('Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
              DataColumn(label: Text('Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
            ],
            rows: momLiveData!.participants
                .asMap()
                .entries
                .map((e) => DataRow(cells: [
                  DataCell(Text('${e.key + 1}', style: const TextStyle(fontSize: 12))),
                  DataCell(Text(e.value.user?.name ?? 'Unknown', style: const TextStyle(fontSize: 12))),
                  DataCell(_statusTag(e.value.status)),
                ]))
                .toList(),
          ),
        ),
      ),
    ]);
  }

  void _showAddParticipantDialog() {
    final participantIds = momLiveData?.participants.map((p) => p.userId).toSet() ?? <int>{};
    setState(() {
      availableUsers = allAdminUsers.where((user) => !participantIds.contains(user.userId)).toList();
      selectedUserIds.clear();
    });
    showDialog<void>(context: context, builder: (_) => _buildAddParticipantModal());
  }

  Widget _buildAddParticipantModal() {
    return Dialog(
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Add Participants', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          if (loadingAdminUsers)
            const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
          else if (availableUsers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('All users are already participants', style: TextStyle(color: Color(0xFF8C8C8C))),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: availableUsers.length,
                itemBuilder: (_, i) {
                  final u = availableUsers[i];
                  return CheckboxListTile(
                    value: selectedUserIds.contains(u.userId),
                    onChanged: (v) {
                      setState(() {
                        if (v ?? false) {
                          selectedUserIds.add(u.userId);
                        } else {
                          selectedUserIds.remove(u.userId);
                        }
                      });
                    },
                    title: Text(u.user?.name ?? u.user?.username ?? 'Unknown'),
                    subtitle: Text(u.user?.email ?? ''),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: selectedUserIds.isEmpty ? null : _handleAddParticipants,
              child: const Text('Add Selected'),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _statusTag(String status) {
    final colorMap = {
      'accepted': const Color(0xFF52C41A),
      'rejected': const Color(0xFFFF4D4F),
      'pending': const Color(0xFFFAAD14),
      'noresponse': const Color(0xFF8C8C8C),
    };
    final color = colorMap[status] ?? const Color(0xFF8C8C8C);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(status.toUpperCase(), style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }

  BoxDecoration _cardBox() => BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(6),
      );

  Widget _infoLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 10, color: Color(0xFF0F2A55))),
        ]),
      );

  String _formatDate(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _formatDateTime(DateTime? date) {
    if (date == null) return '—';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class PointItem {
  PointItem({
    required this.id,
    required this.point,
    required this.dueDate,
    required this.responsibleId,
    required this.responsibleName,
  });
  final int id;
  final String point;
  final DateTime dueDate;
  final int responsibleId;
  final String responsibleName;
}
