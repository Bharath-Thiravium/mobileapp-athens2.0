// ignore_for_file: curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../services/ergon_service.dart';
import 'followup_form.dart';
import 'finance_form_dialog.dart';
import 'manpower_machinery_screen.dart';

class ErgonOperationsScreen extends StatefulWidget {
  const ErgonOperationsScreen(
      {super.key,
      required this.kind,
      required this.service,
      required this.back});
  final String kind;
  final ErgonService service;
  final VoidCallback back;
  @override
  State<ErgonOperationsScreen> createState() => _State();
}

class _State extends State<ErgonOperationsScreen> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true, showFollowupForm = false;
  String? financeKind;
  String get kind => financeKind ?? widget.kind;
  String get resource =>
      {
        'followups': 'followups',
        'expenses': 'expenses',
        'advances': 'advances',
        'resources': 'resource-allocations'
      }[kind] ??
      'ledger';
  String get title =>
      {
        'followups': 'Follow-up Management',
        'expenses': 'Expense Management Dashboard',
        'advances': 'Advance Requests Dashboard',
        'resources': 'Manpower & Machinery'
      }[kind] ??
      'Financial Ledger';
  String get action =>
      {
        'followups': 'New Follow-up',
        'expenses': 'Submit Expense',
        'advances': 'Request Advance',
        'resources': 'Allocate Resource'
      }[kind] ??
      'Add Entry';
  @override
  void initState() {
    super.initState();
    financeKind = kind == 'expenses' || kind == 'advances' ? widget.kind : null;
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    rows = await widget.service.records(resource);
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (kind == 'resources') {
      return ManpowerMachineryScreen(service: widget.service, back: widget.back);
    }
    if (kind == 'followups' && showFollowupForm)
      return FollowupForm(
          service: widget.service,
          back: () => setState(() => showFollowupForm = false),
          saved: load);
    final finance = kind == 'expenses' || kind == 'advances';
    return RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            IconButton(
                onPressed: widget.back, icon: const Icon(Icons.arrow_back)),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold))),
            if (finance) ...[
              OutlinedButton.icon(
                  onPressed: () => _finance('advances'),
                  icon: const Icon(Icons.account_balance_wallet_outlined,
                      size: 14),
                  label: const Text('Advances')),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                  onPressed: () => _finance('expenses'),
                  icon: const Icon(Icons.receipt_long_outlined, size: 14),
                  label: const Text('Expenses')),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.help_outline, size: 14),
                  label: const Text('Help')),
              const SizedBox(width: 6)
            ] else ...[
              OutlinedButton.icon(
                  onPressed: load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh')),
              const SizedBox(width: 8)
            ],
            FilledButton.icon(
                onPressed: _form,
                icon: const Icon(Icons.add),
                label: Text(action))
          ]),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (_, s) {
            final w = s.maxWidth > 700
                ? (s.maxWidth - 30) / 4
                : (s.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              _card(
                  finance
                      ? (kind == 'expenses'
                          ? 'Total Expenses Submitted'
                          : 'Total Advances Requested')
                      : 'Total Records',
                  rows.length,
                  Colors.blue,
                  w),
              _card(
                  kind == 'expenses' ? 'Pending Review' : 'Pending Approval',
                  rows
                      .where((e) =>
                          '${e['status']}'.contains('pending') ||
                          '${e['status']}'.contains('submitted'))
                      .length,
                  Colors.orange,
                  w),
              _card(
                  kind == 'expenses'
                      ? 'Approved / Reimbursed'
                      : 'Approved / Paid',
                  rows
                      .where((e) =>
                          e['status'] == 'completed' ||
                          e['status'] == 'approved' ||
                          e['status'] == 'paid')
                      .length,
                  Colors.green,
                  w),
              _card(
                  'Rejected',
                  rows.where((e) => e['status'] == 'rejected').length,
                  Colors.red,
                  w)
            ]);
          }),
          const SizedBox(height: 14),
          Container(
              padding: const EdgeInsets.all(12),
              decoration: _box(),
              child: const TextField(
                  decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText:
                          'Search employee, category, project, reason...'))),
          const SizedBox(height: 12),
          Container(
              height: 320,
              decoration: _box(),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : rows.isEmpty
                      ? const Center(
                          child: Text('No records match the current filters.'))
                      : ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, i) {
                            final r = rows[i];
                            return ListTile(
                                title: Text(
                                    '${r['title'] ?? r['description'] ?? r['resource_name'] ?? r['reference_number'] ?? 'Record ${r['id']}'}'),
                                subtitle: Text('${r['status'] ?? ''}'),
                                trailing: Text(
                                    '${r['amount'] ?? r['daily_rate'] ?? ''}'));
                          }))
        ]));
  }

  Widget _card(String t, dynamic v, Color c, double w) => Container(
      width: w,
      height: 95,
      padding: const EdgeInsets.all(14),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 10)),
        const Spacer(),
        Text('$v',
            style:
                TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: c))
      ]));
  Future<void> _finance(String value) async {
    setState(() => financeKind = value);
    await load();
  }

  Future<void> _form() async {
    if (kind == 'followups') {
      setState(() => showFollowupForm = true);
      return;
    }
    if (kind == 'expenses' || kind == 'advances') {
      await showDialog(
          context: context,
          builder: (_) => FinanceFormDialog(
              kind: kind, service: widget.service, onSaved: load));
      return;
    }
    final key = GlobalKey<FormState>(),
        name = TextEditingController(),
        date = TextEditingController(),
        amount = TextEditingController(),
        desc = TextEditingController();
    await showDialog(
        context: context,
        builder: (x) => AlertDialog(
                title: Text(action),
                content: SizedBox(
                    width: 620,
                    child: Form(
                        key: key,
                        child: SingleChildScrollView(
                            child: Column(children: [
                          TextFormField(
                              controller: name,
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                              decoration: InputDecoration(
                                  labelText: kind == 'resources'
                                      ? 'Resource Name *'
                                      : 'Title / Type *')),
                          TextFormField(
                              controller: date,
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'Required' : null,
                              decoration: const InputDecoration(
                                  labelText: 'Date (YYYY-MM-DD) *')),
                          TextField(
                              controller: amount,
                              decoration: const InputDecoration(
                                  labelText: 'Amount / Daily Rate')),
                          TextField(
                              controller: desc,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                  labelText: 'Description / Reason')),
                          const SizedBox(height: 12),
                          Container(
                              height: 80,
                              decoration: BoxDecoration(
                                  border:
                                      Border.all(color: Colors.grey.shade300)),
                              child: const Center(
                                  child: Text('Upload attachment image/PDF')))
                        ])))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(x),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () async {
                        if (!(key.currentState?.validate() ?? false)) return;
                        final body = <String, dynamic>{
                          'title': name.text,
                          'description': desc.text,
                          'status':
                              kind == 'followups' ? 'scheduled' : 'submitted'
                        };
                        if (kind == 'followups')
                          body.addAll({
                            'followup_type': 'standalone',
                            'followup_date': date.text,
                            'due_date': date.text,
                            'priority': 'medium'
                          });
                        else if (kind == 'expenses')
                          body.addAll({
                            'category': 'other',
                            'amount': double.tryParse(amount.text) ?? 0,
                            'expense_date': date.text,
                            'payment_method': 'employee_paid'
                          });
                        else if (kind == 'advances')
                          body.addAll({
                            'advance_type': name.text,
                            'amount': double.tryParse(amount.text) ?? 0,
                            'reason': desc.text,
                            'expected_repayment_date': date.text
                          });
                        else if (kind == 'resources')
                          body.addAll({
                            'resource_type': 'manpower',
                            'resource_name': name.text,
                            'daily_rate': double.tryParse(amount.text) ?? 0,
                            'start_date': date.text,
                            'status': 'available'
                          });
                        else
                          body.addAll({
                            'entry_type': 'credit',
                            'category': 'other',
                            'amount': double.tryParse(amount.text) ?? 0,
                            'date': date.text
                          });
                        try {
                          await widget.service.createRecord(resource, body);
                          if (x.mounted) Navigator.pop(x);
                          await load();
                        } on ApiException catch (e) {
                          if (x.mounted)
                            ScaffoldMessenger.of(x).showSnackBar(
                                SnackBar(content: Text(e.message)));
                        }
                      },
                      child: const Text('Submit'))
                ]));
    name.dispose();
    date.dispose();
    amount.dispose();
    desc.dispose();
  }
}

BoxDecoration _box() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
