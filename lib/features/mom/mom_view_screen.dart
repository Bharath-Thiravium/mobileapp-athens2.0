import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/mom_service.dart';
import 'mom_models.dart';

class MomViewScreen extends StatefulWidget {
  const MomViewScreen({required this.momId, super.key});
  final int momId;
  @override
  State<MomViewScreen> createState() => _MomViewScreenState();
}

class _MomViewScreenState extends State<MomViewScreen> {
  late MomService service;
  Mom? mom;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    service = MomService(context.read<AuthProvider>().api);
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final m = await service.get(widget.momId);
      setState(() => mom = m);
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
        title: const Text('Meeting Details'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : mom == null
              ? const Center(child: Text('Meeting not found'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Meeting Details',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _buildDetailRow('Title', mom!.title),
                        const SizedBox(height: 12),
                        _buildDetailRow('Agenda', mom!.agenda),
                        const SizedBox(height: 12),
                        _buildDetailRow('Date & Time', _formatDateTime(mom!.meetingDatetime)),
                        const SizedBox(height: 12),
                        _buildDetailRow('Status', mom!.status.toUpperCase()),
                        const SizedBox(height: 12),
                        _buildDetailRow('Participants', '${mom!.participants.length}'),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    const Text('Participants',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: mom!.participants.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(
                                  child: Text('No participants',
                                      style: TextStyle(color: Color(0xFF8C8C8C)))))
                          : Column(
                              children: mom!.participants
                                  .map((p) => Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Row(children: [
                                      Expanded(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(p.user?.name ?? 'Unknown',
                                              style: const TextStyle(fontWeight: FontWeight.w600)),
                                          Text(p.user?.email ?? '',
                                              style: const TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                                        ]),
                                      ),
                                    ]),
                                  ))
                                  .toList(),
                            ),
                    ),
                  ]),
                ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(children: [
      SizedBox(
        width: 100,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
    ]);
  }

  String _formatDateTime(DateTime? date) {
    if (date == null) return '—';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
