import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/mom_service.dart';
import 'mom_models.dart';

class MomEditScreen extends StatefulWidget {
  const MomEditScreen({required this.momId, super.key});
  final int momId;
  @override
  State<MomEditScreen> createState() => _MomEditScreenState();
}

class _MomEditScreenState extends State<MomEditScreen> {
  late MomService service;
  late ApiClient api;
  Mom? mom;
  bool loading = true;
  bool saving = false;
  List<User> availableUsers = [];
  bool loadingUsers = false;

  final titleController = TextEditingController();
  final agendaController = TextEditingController();
  DateTime? selectedDateTime;
  Set<int> selectedParticipantIds = {};

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    api = auth.api;
    service = MomService(api);
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final m = await service.get(widget.momId);
      setState(() {
        mom = m;
        titleController.text = m.title;
        agendaController.text = m.agenda;
        selectedDateTime = m.meetingDatetime;
        selectedParticipantIds = m.participants.map((p) => p.userId).toSet();
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadAvailableUsers() async {
    if (loadingUsers) return;
    setState(() => loadingUsers = true);
    try {
      final response = await api.get('/api/workforce/employees/participants/');
      final raw = response is List ? response : (response is Map ? response['results'] ?? [] : []);
      final users = (raw as List)
          .map((u) => User(
            id: (u['id'] as num).toInt(),
            name: u['full_name'] ?? u['name'] ?? u['username'] ?? '',
            email: u['email'] ?? '',
            username: u['username'] ?? '',
          ))
          .toList();
      setState(() => availableUsers = users);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to load users')));
    } finally {
      if (mounted) setState(() => loadingUsers = false);
    }
  }

  Future<void> _save() async {
    if (titleController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter title')));
      return;
    }
    if (agendaController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter agenda')));
      return;
    }
    if (selectedDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select date and time')));
      return;
    }
    if (selectedParticipantIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one participant')));
      return;
    }

    setState(() => saving = true);
    try {
      await service.update(widget.momId, {
        'title': titleController.text,
        'agenda': agendaController.text,
        'meeting_datetime': selectedDateTime!.toIso8601String(),
        'participants_ids': selectedParticipantIds.toList(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Meeting updated successfully')));
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    agendaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Meeting')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (mom == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Meeting')),
        body: const Center(child: Text('Meeting not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Meeting'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Edit Meeting', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        TextField(
          controller: titleController,
          decoration: InputDecoration(
            labelText: 'Title *',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: agendaController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Agenda *',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: selectedDateTime ?? DateTime.now(),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) {
              if (mounted) {
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(selectedDateTime ?? DateTime.now()),
                );
                if (time != null) {
                  setState(() {
                    selectedDateTime = DateTime(picked.year, picked.month, picked.day, time.hour, time.minute);
                  });
                }
              }
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFD9D9D9)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              selectedDateTime == null ? 'Select date and time *' : _formatDateTime(selectedDateTime!),
              style: TextStyle(
                color: selectedDateTime == null ? const Color(0xFF8C8C8C) : Colors.black,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Participants *', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () async {
            await _loadAvailableUsers();
            if (mounted) {
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Select Participants'),
                  content: SizedBox(
                    width: 400,
                    child: loadingUsers
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            itemCount: availableUsers.length,
                            itemBuilder: (_, i) {
                              final u = availableUsers[i];
                              return CheckboxListTile(
                                value: selectedParticipantIds.contains(u.id),
                                onChanged: (v) {
                                  setState(() {
                                    if (v ?? false) {
                                      selectedParticipantIds.add(u.id);
                                    } else {
                                      selectedParticipantIds.remove(u.id);
                                    }
                                  });
                                },
                                title: Text(u.name),
                                subtitle: Text(u.email),
                              );
                            },
                          ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFD9D9D9)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${selectedParticipantIds.length} participant(s) selected',
              style: const TextStyle(color: Colors.black),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: saving ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
          child: Text(saving ? 'Saving...' : 'Update Meeting'),
        ),
      ]),
    );
  }

  String _formatDateTime(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
