import 'package:flutter/material.dart';
import '../../services/ergon_service.dart';

class ManpowerMachineryScreen extends StatefulWidget {
  const ManpowerMachineryScreen(
      {super.key, required this.service, required this.back});
  final ErgonService service;
  final VoidCallback back;
  @override
  State<ManpowerMachineryScreen> createState() => _State();
}

class _State extends State<ManpowerMachineryScreen> {
  List<Map<String, dynamic>> people = [], machines = [], assigned = [];
  bool loading = true;
  int tab = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    final v = await Future.wait([
      widget.service.records('manpower'),
      widget.service.records('machinery'),
      widget.service.records('resource-allocations')
    ]);
    if (mounted) {
      setState(() {
        people = v[0];
        machines = v[1];
        assigned = v[2];
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Row(children: [
          IconButton(
              onPressed: widget.back, icon: const Icon(Icons.arrow_back)),
          const Icon(Icons.engineering_outlined),
          const SizedBox(width: 8),
          const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Manpower & Machinery',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text('Resource allocation and utilization tracking',
                    style: TextStyle(fontSize: 10, color: Color(0xFF64748B)))
              ])),
          OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.help_outline, size: 13),
              label: const Text('Help')),
          const SizedBox(width: 5),
          FilledButton.icon(
              onPressed: _form,
              icon: const Icon(Icons.add, size: 13),
              label: const Text('Allocate Resource')),
          const SizedBox(width: 5),
          OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.location_on_outlined, size: 13),
              label: const Text('Assign to Site')),
          const SizedBox(width: 5),
          OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.download_outlined, size: 13),
              label: const Text('Export Report')),
          const SizedBox(width: 5),
          OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.bar_chart, size: 13),
              label: const Text('View Analytics'))
        ]),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (_, s) {
          final w =
              s.maxWidth > 760 ? (s.maxWidth - 50) / 6 : (s.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            _card('Total Manpower', people.length, Colors.blue, w),
            _card('Active Machinery', machines.length, Colors.indigo, w),
            _card('Assigned Resources', assigned.length, Colors.green, w),
            _card('Available Resources', people.length + machines.length,
                Colors.cyan, w),
            _card(
                'Monthly Cost',
                '₹${[
                  ...people,
                  ...machines
                ].fold<num>(0, (a, e) => a + (num.tryParse('${e['daily_rate'] ?? 0}') ?? 0))}',
                Colors.amber,
                w),
            _card('Site Allocations', assigned.length, Colors.teal, w)
          ]);
        }),
        const SizedBox(height: 14),
        Container(
            padding: const EdgeInsets.all(6),
            decoration: _box(),
            child: Wrap(
                spacing: 4,
                children: [
                  'Manpower',
                  'Machinery',
                  'Site Allocation',
                  'Utilization Reports',
                  'Maintenance',
                  'Expenses'
                ]
                    .asMap()
                    .entries
                    .map((e) => ChoiceChip(
                        label: Text(e.value),
                        selected: tab == e.key,
                        onSelected: (_) => setState(() => tab = e.key)))
                    .toList())),
        const SizedBox(height: 12),
        Container(
            padding: const EdgeInsets.all(12),
            decoration: _box(),
            child: Column(children: [
              Row(children: [
                const Expanded(
                    child: TextField(
                        decoration: InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText:
                                'Search by resource, role, site, operator'))),
                const SizedBox(width: 8),
                SizedBox(width: 145, child: _filter('All sites'))
              ]),
              const SizedBox(height: 7),
              SizedBox(width: double.infinity, child: _filter('All roles')),
              const SizedBox(height: 7),
              SizedBox(width: double.infinity, child: _filter('All status')),
              const SizedBox(height: 7),
              SizedBox(width: double.infinity, child: _filter('All shifts')),
              const SizedBox(height: 7),
              SizedBox(width: double.infinity, child: _filter('Name A-Z')),
              const SizedBox(height: 7),
              Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                      onPressed: () {}, child: const Text('Clear')))
            ])),
        const SizedBox(height: 12),
        Container(
            height: 300,
            decoration: _box(),
            child: Column(children: [
              Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  color: const Color(0xFFF8FAFC),
                  child: const Row(children: [
                    Expanded(flex: 2, child: Text('EMPLOYEE NAME')),
                    Expanded(child: Text('ROLE')),
                    Expanded(child: Text('SKILL TYPE')),
                    Expanded(child: Text('CONTACT')),
                    Expanded(child: Text('DAILY RATE')),
                    Expanded(child: Text('ASSIGNED SITE')),
                    Expanded(child: Text('STATUS')),
                    Expanded(child: Text('AVAILABILITY')),
                    Expanded(child: Text('SHIFT')),
                    Text('ACTIONS')
                  ])),
              const Divider(height: 1),
              Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : _list())
            ])),
        const SizedBox(height: 12),
        Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: _box(),
            child: Row(children: [
              Text(
                  'Showing 0 of ${tab == 1 ? machines.length : tab == 2 ? assigned.length : people.length} records'),
              const Spacer(),
              const Icon(Icons.chevron_left, size: 16),
              const SizedBox(width: 8),
              const Text('Page 1 / 1'),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 16)
            ]))
      ]));
  Widget _filter(String hint) => DropdownButtonFormField<String>(
      isDense: true,
      items: const [],
      onChanged: (_) {},
      decoration: InputDecoration(hintText: hint));
  Widget _list() {
    final r = tab == 1
        ? machines
        : tab == 2
            ? assigned
            : people;
    if (r.isEmpty) {
      return const Center(
          child: Text('No resources match the current filters.'));
    }
    return ListView.separated(
        itemCount: r.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) => ListTile(
            leading: Icon(tab == 1
                ? Icons.precision_manufacturing
                : Icons.person_outline),
            title: Text('${r[i]['name'] ?? r[i]['site_name'] ?? 'Resource'}'),
            subtitle: Text(
                '${r[i]['role'] ?? r[i]['type'] ?? r[i]['resource_type'] ?? ''} • ${r[i]['assigned_site'] ?? r[i]['site_name'] ?? 'Unassigned'}'),
            trailing: Text('${r[i]['status'] ?? r[i]['availability'] ?? ''}')));
  }

  Widget _card(String t, dynamic v, Color c, double w) => Container(
      width: w,
      height: 100,
      padding: const EdgeInsets.all(14),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        const Spacer(),
        Text('$v',
            style:
                TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c))
      ]));
  Future<void> _form() async {
    final key = GlobalKey<FormState>(),
        name = TextEditingController(),
        role = TextEditingController(),
        site = TextEditingController(),
        rate = TextEditingController();
    String type = 'manpower';
    await showDialog(
        context: context,
        builder: (d) => StatefulBuilder(
            builder: (_, setLocal) => AlertDialog(
                    title: const Text('Allocate Resource'),
                    content: SizedBox(
                        width: 620,
                        child: Form(
                            key: key,
                            child: Wrap(spacing: 12, runSpacing: 12, children: [
                              _field(name, 'Resource Name *', true),
                              SizedBox(
                                  width: 285,
                                  child: DropdownButtonFormField(
                                      initialValue: type,
                                      items: const [
                                        DropdownMenuItem(
                                            value: 'manpower',
                                            child: Text('Manpower')),
                                        DropdownMenuItem(
                                            value: 'machinery',
                                            child: Text('Machinery'))
                                      ],
                                      onChanged: (v) =>
                                          setLocal(() => type = v!),
                                      decoration: const InputDecoration(
                                          labelText: 'Type *'))),
                              _field(
                                  role,
                                  type == 'manpower'
                                      ? 'Role *'
                                      : 'Machinery Type *',
                                  true),
                              _field(site, 'Site Assignment'),
                              _field(rate, 'Daily Rate')
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () async {
                            if (!(key.currentState?.validate() ?? false)) {
                              return;
                            }
                            await widget.service.createRecord(
                                type,
                                type == 'manpower'
                                    ? {
                                        'name': name.text,
                                        'role': role.text,
                                        'assigned_site': site.text,
                                        'daily_rate':
                                            double.tryParse(rate.text),
                                        'availability': 'available',
                                        'status': 'available'
                                      }
                                    : {
                                        'name': name.text,
                                        'type': role.text,
                                        'assigned_site': site.text,
                                        'daily_rate':
                                            double.tryParse(rate.text),
                                        'status': 'available',
                                        'maintenance_status': 'active'
                                      });
                            if (d.mounted) Navigator.pop(d);
                            await load();
                          },
                          child: const Text('Save Allocation'))
                    ])));
    for (final c in [name, role, site, rate]) {
      c.dispose();
    }
  }

  Widget _field(TextEditingController c, String l, [bool req = false]) =>
      SizedBox(
          width: 285,
          child: TextFormField(
              controller: c,
              validator: req
                  ? (v) => v == null || v.isEmpty ? 'Required' : null
                  : null,
              decoration: InputDecoration(labelText: l)));
}

BoxDecoration _box() => BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE2E8F0)),
    borderRadius: BorderRadius.circular(7));
