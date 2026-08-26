import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../services/ptw_service.dart';
import '../../services/ptw_pdf_service.dart';
import '../../core/widgets/digital_signature.dart';
import 'ptw_models.dart';

// Permit creation accepts these stable choice codes even if the optional
// permit-types master-data endpoint is temporarily unavailable.
const _fallbackPermitTypes = <PtwPermitType>[
  PtwPermitType(id: 0, name: 'General Work', category: 'general'),
  PtwPermitType(id: 0, name: 'Hot Work', category: 'hot_work'),
  PtwPermitType(id: 0, name: 'Confined Space', category: 'confined_space'),
  PtwPermitType(id: 0, name: 'Electrical Work', category: 'electrical'),
  PtwPermitType(id: 0, name: 'Excavation', category: 'excavation'),
  PtwPermitType(id: 0, name: 'Work at Height', category: 'work_at_height'),
  PtwPermitType(id: 0, name: 'Lifting Operation', category: 'lifting'),
  PtwPermitType(id: 0, name: 'Chemical Handling', category: 'chemical_handling'),
  PtwPermitType(id: 0, name: 'Radiography', category: 'radiography'),
  PtwPermitType(id: 0, name: 'Demolition', category: 'demolition'),
  PtwPermitType(id: 0, name: 'Vehicle Entry', category: 'vehicle_entry'),
  PtwPermitType(id: 0, name: 'Isolation / LOTO', category: 'isolation'),
];

class PtwScreen extends StatefulWidget {
  const PtwScreen({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  State<PtwScreen> createState() => _PtwScreenState();
}

class _PtwScreenState extends State<PtwScreen> {
  late PtwService service;
  List<PtwTemplate> templates = const [];
  List<PtwPermitType> types = const [];
  List<PtwPermit> permits = const [];
  PtwTemplate? selected;
  bool loading = true;
  String? templateError;
  String? permitsError;
  bool creating = false;

  bool get canCreate => selected != null;

  String get nextPermitNumber {
    var highest = 0;
    for (final permit in permits) {
      final match = RegExp(r'(\d+)$').firstMatch(permit.number.trim());
      highest = [highest, int.tryParse(match?.group(1) ?? '') ?? 0]
          .reduce((current, value) => current > value ? current : value);
    }
    return 'PTW-${(highest + 1).toString().padLeft(3, '0')}';
  }

  @override
  void initState() {
    super.initState();
    service = PtwService(context.read<AuthProvider>().api);
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      templateError = null;
      permitsError = null;
    });
    final auth = context.read<AuthProvider>();
    final projectId = auth.project?.id ?? auth.user?.projectId;

    try {
      templates = await service.templates(projectId);
      if (!templates.contains(selected)) {
        selected = templates.isEmpty ? null : templates.first;
      }
    } on ApiException catch (e) {
      templateError = e.message;
      templates = const [];
      selected = null;
    }
    types = _fallbackPermitTypes;
    try {
      final result = await service.permits(projectId: projectId);
      permits = result.results;
    } on ApiException catch (e) {
      permitsError = e.message;
      permits = const [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          InkWell(
              onTap: widget.onBack,
              child: const Row(children: [
                Icon(Icons.home_outlined, size: 13, color: Color(0xFF64748B)),
                SizedBox(width: 8),
                Text('/  PTW Management', style: TextStyle(fontSize: 11))
              ])),
          const SizedBox(height: 12),
          const Text('Permit to Work',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const Divider(height: 8),
          Container(
              color: const Color(0xFFF3F4F6),
              padding: const EdgeInsets.fromLTRB(36, 30, 36, 35),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text('Permit to Work',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700))),
                      OutlinedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.help_outline, size: 15),
                          label: const Text('Help')),
                      FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB)),
                          onPressed: canCreate
                              ? () => setState(() => creating = true)
                              : null,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Create Permit')),
                      OutlinedButton.icon(
                          onPressed: canCreate
                              ? () => setState(() => creating = true)
                              : null,
                          icon: const Icon(Icons.auto_awesome_outlined,
                              size: 16),
                          label: const Text('Smart PTW'))
                    ]),
                    const SizedBox(height: 14),
                    LayoutBuilder(builder: (_, constraints) {
                      final compact = constraints.maxWidth < 440;
                      final selector = SizedBox(
                          width: compact ? constraints.maxWidth : 300,
                          child: DropdownButtonFormField<PtwTemplate>(
                              initialValue: selected,
                              hint: const Text('Select template'),
                              isExpanded: true,
                              items: templates
                                  .map((t) => DropdownMenuItem(
                                      value: t,
                                      child: Text('${t.name} v${t.version}',
                                          overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (value) =>
                                  setState(() => selected = value)));
                      return compact
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Select PTW Template:',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 8),
                                selector,
                              ])
                          : Row(children: [
                              const Text('Select PTW Template:',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(width: 12),
                              selector,
                            ]);
                    }),
                    if (selected != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                              'Assigned company template: ${selected!.name}',
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF2563EB)))),
                    const SizedBox(height: 18),
                    Row(children: [
                      TextButton.icon(
                          onPressed: () => setState(() => creating = false),
                          icon: const Icon(Icons.list_alt_outlined, size: 14),
                          label: const Text('All Permits')),
                      const SizedBox(width: 8),
                      TextButton.icon(
                          onPressed: canCreate
                              ? () => setState(() => creating = true)
                              : null,
                          icon: const Icon(Icons.add_box_outlined, size: 14),
                          label: const Text('Create Permit')),
                    ]),
                    const Divider(height: 20),
                    if (creating && selected != null)
                      Column(children: [
                        DynamicPtwForm(
                            template: selected!,
                            permitTypes: types,
                            permitNumber: nextPermitNumber,
                            service: service,
                            onCancel: () => setState(() => creating = false),
                            onCreated: () async {
                              setState(() => creating = false);
                              await load();
                            })
                      ])
                    else
                      _PermitList(service: service),
                  ])),
        ]));
  }
}

class _PermitList extends StatefulWidget {
  const _PermitList({required this.service});
  final PtwService service;
  @override
  State<_PermitList> createState() => _PermitListState();
}

class _PermitListState extends State<_PermitList> {
  List<PtwPermit> permits = const [];
  int totalCount = 0;
  int currentPage = 1;
  static const pageSize = 20;
  String searchText = '';
  String? statusFilter;
  DateTime? dateFrom;
  DateTime? dateTo;
  final Set<int> selectedPermitIds = <int>{};
  final ScrollController _tableScrollController = ScrollController();
  bool exporting = false;
  bool loading = true;

  final statusOptions = const [
    'draft', 'pending_verification', 'verified', 'pending_approval',
    'approved', 'rejected', 'in_progress', 'completed', 'closed', 'suspended', 'cancelled'
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => loading = true);
    try {
      final auth = context.read<AuthProvider>();
      final projectId = auth.project?.id ?? auth.user?.projectId;
      final result = await widget.service.permits(
        projectId: projectId,
        page: currentPage,
        pageSize: pageSize,
        search: searchText.isEmpty ? null : searchText,
        status: statusFilter,
        dateFrom: _apiDate(dateFrom),
        dateTo: _apiDate(dateTo),
      );
      if (!mounted) return;
      setState(() {
        permits = result.results;
        totalCount = result.total;
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    _tableScrollController.dispose();
    super.dispose();
  }

  String? _apiDate(DateTime? value) => value == null
      ? null
      : '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _dateLabel(DateTime? value, String placeholder) => value == null
      ? placeholder
      : '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';

  Future<void> _chooseDate({required bool isStart}) async {
    final value = isStart ? dateFrom : dateTo;
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        dateFrom = picked;
        if (dateTo != null && dateTo!.isBefore(picked)) dateTo = null;
      } else {
        dateTo = picked;
      }
      currentPage = 1;
    });
    await _load();
  }

  Future<void> _deletePermit(PtwPermit permit) async {
    try {
      await widget.service.deletePermit(permit.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Permit ${permit.number} deleted')));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  bool _canDelete(PtwPermit permit) {
    final userId = context.read<AuthProvider>().user?.id;
    final status = permit.status.toLowerCase().trim();
    return userId != null && permit.createdBy == userId &&
        (status == 'draft' || status == 'rejected');
  }

  Future<void> _confirmDelete(List<PtwPermit> targets) async {
    final deletable = targets.where(_canDelete).toList();
    if (deletable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Only your draft or rejected permits can be deleted.')));
      return;
    }
    final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: Text(deletable.length == 1 ? 'Delete permit?' : 'Delete selected permits?'),
              content: Text(deletable.length == 1
                  ? 'This will permanently delete ${deletable.first.number}.'
                  : '${deletable.length} selected permits will be permanently deleted.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Delete')),
              ],
            ));
    if (approved != true) return;
    try {
      await Future.wait(deletable.map((permit) => widget.service.deletePermit(permit.id)));
      selectedPermitIds.removeAll(deletable.map((permit) => permit.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${deletable.length} permit${deletable.length == 1 ? '' : 's'} deleted.')));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'draft': return 'default';
      case 'pending_verification': return 'processing';
      case 'verified': return 'success';
      case 'pending_approval': return 'warning';
      case 'approved': return 'success';
      case 'rejected': return 'error';
      case 'in_progress': return 'processing';
      case 'completed': return 'purple';
      case 'closed': return 'purple';
      case 'suspended': return 'warning';
      case 'cancelled': return 'default';
      default: return 'default';
    }
  }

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
                    onSubmitted: (s) {
                      setState(() { searchText = s; currentPage = 1; });
                      _load();
                    },
                    onChanged: (s) => searchText = s,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                        hintText: 'Search permits',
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
                    isExpanded: true,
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
                    items: [const DropdownMenuItem(
                        value: null,
                        child: Text('All Statuses', overflow: TextOverflow.ellipsis)),
                      ...statusOptions.map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s.replaceAll('_', ' ').toUpperCase(),
                              overflow: TextOverflow.ellipsis)))].toList(),
                    onChanged: (v) {
                      setState(() { statusFilter = v; currentPage = 1; });
                      _load();
                    })),
            _dateFilter('Start date', dateFrom, () => _chooseDate(isStart: true)),
            _dateFilter('End date', dateTo, () => _chooseDate(isStart: false)),
            SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                    onPressed: _load,
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: const BorderSide(color: Color(0xFFD9D9D9)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        foregroundColor: const Color(0xFF1F2937)),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Refresh', style: TextStyle(fontSize: 13)))),
            OutlinedButton.icon(
                onPressed: selectedPermitIds.isEmpty || exporting
                    ? null
                    : _exportSelectedPdf,
                icon: exporting
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_outlined, size: 15),
                label: Text('Bulk Export (${selectedPermitIds.length})')),
            OutlinedButton.icon(
                onPressed: selectedPermitIds.isEmpty
                    ? null
                    : () => _confirmDelete(permits
                        .where((permit) => selectedPermitIds.contains(permit.id))
                        .toList()),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                icon: const Icon(Icons.delete_outline, size: 15),
                label: Text('Delete Selected (${selectedPermitIds.length})')),
            if (selectedPermitIds.isNotEmpty)
              TextButton(
                  onPressed: () => setState(selectedPermitIds.clear),
                  child: const Text('Clear selection')),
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
              : permits.isEmpty
                  ? const Padding(padding: EdgeInsets.all(48),
                      child: Center(child: Text('No permits found',
                          style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(children: [
                      Scrollbar(
                          controller: _tableScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                              controller: _tableScrollController,
                              scrollDirection: Axis.horizontal,
                              child: _buildTable(permits))),
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: Color(0xFFF0F0F0)))),
                          child: Row(children: [
                            Text('$totalCount records',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF595959))),
                            const Spacer(),
                            IconButton(
                                onPressed: currentPage > 1 ? () { setState(() => currentPage--); _load(); } : null,
                                icon: const Icon(Icons.chevron_left, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            ...List.generate(totalPages, (i) => i)
                                .where((i) => (i - (currentPage - 1)).abs() <= 2)
                                .map((i) => GestureDetector(
                                    onTap: () { setState(() => currentPage = i + 1); _load(); },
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
                                onPressed: currentPage < totalPages ? () { setState(() => currentPage++); _load(); } : null,
                                icon: const Icon(Icons.chevron_right, size: 18),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28)),
                            const SizedBox(width: 8),
                            const Text('$pageSize / page',
                                style: TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
                          ])),
                    ])),
    ]);
  }

  Widget _dateFilter(String hint, DateTime? value, VoidCallback onTap) => SizedBox(
      width: 190,
      height: 36,
      child: InkWell(
          onTap: onTap,
          child: InputDecorator(
              decoration: InputDecoration(
                  suffixIcon: const Icon(Icons.calendar_today_outlined, size: 15),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFD9D9D9)))),
              child: Text(_dateLabel(value, hint), style: TextStyle(fontSize: 12, color: value == null ? const Color(0xFF94A3B8) : const Color(0xFF1F2937))))));

  Future<void> _exportSelectedPdf() async {
    final selected = permits
        .where((permit) => selectedPermitIds.contains(permit.id))
        .toList();
    if (selected.isEmpty) return;
    setState(() => exporting = true);
    try {
      final document = pw.Document();
      document.addPage(pw.MultiPage(
          build: (_) => [
                pw.Text('Permit to Work - Bulk Export',
                    style: pw.TextStyle(
                        fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 5),
                pw.Text('Generated ${DateTime.now().toLocal()}'),
                pw.SizedBox(height: 14),
                pw.Table.fromTextArray(
                    headers: const [
                      'Permit Number',
                      'Type',
                      'Status',
                      'Verifier',
                      'Approver',
                      'Location',
                      'Workflow'
                    ],
                    data: selected
                        .map((permit) => [
                              permit.number,
                              permit.type,
                              permit.status,
                              permit.verifier,
                              permit.approver,
                              permit.location,
                              permit.workflow,
                            ])
                        .toList()),
              ]));
      await Printing.sharePdf(
          bytes: await document.save(),
          filename: 'PTW-bulk-export-${DateTime.now().millisecondsSinceEpoch}.pdf');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${selected.length} permits exported.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not export permits: $error')));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget _buildTable(List<PtwPermit> permits) {
    final allSelected = permits.isNotEmpty && permits.every((p) => selectedPermitIds.contains(p.id));
    return DataTable(
        headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAFAFA)),
        headingRowHeight: 42,
        dataRowMinHeight: 56,
        dataRowMaxHeight: 56,
        horizontalMargin: 10,
        columnSpacing: 12,
        dividerThickness: 1,
        headingTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1F2937)),
        columns: [
          DataColumn(label: Checkbox(value: allSelected, onChanged: (value) => setState(() {
            if (value ?? false) { selectedPermitIds.addAll(permits.map((p) => p.id)); }
            else { selectedPermitIds.removeAll(permits.map((p) => p.id)); }
          }))),
          const DataColumn(label: Text('Permit Number')),
          const DataColumn(label: Text('Type')),
          const DataColumn(label: Text('Status')),
          const DataColumn(label: Text('Verifier')),
          const DataColumn(label: Text('Verifier Status')),
          const DataColumn(label: Text('Approver')),
          const DataColumn(label: Text('Approver Type')),
          const DataColumn(label: Text('Workflow Status')),
          const DataColumn(label: Text('Location')),
          const DataColumn(label: Text('Planned Start')),
          const DataColumn(label: Text('Planned End')),
          const DataColumn(label: Text('Actions')),
        ],
        rows: permits.map((p) => DataRow(cells: [
          DataCell(Checkbox(value: selectedPermitIds.contains(p.id), onChanged: (value) => setState(() {
            if (value ?? false) { selectedPermitIds.add(p.id); } else { selectedPermitIds.remove(p.id); }
          }))),
          DataCell(Text(p.number.isEmpty ? 'Awaiting #' : p.number,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1677FF)))),
          DataCell(Text(p.type.isEmpty ? '—' : p.type, style: const TextStyle(fontSize: 13))),
          DataCell(_statusTag(p.status)),
          DataCell(Text(p.verifier.isEmpty ? '—' : p.verifier, style: const TextStyle(fontSize: 13))),
          DataCell(_statusTag(p.verifierStatus.isEmpty ? 'Pending' : p.verifierStatus)),
          DataCell(Text(p.approver.isEmpty ? '—' : p.approver, style: const TextStyle(fontSize: 13))),
          DataCell(Text(p.approverType.isEmpty ? '—' : p.approverType, style: const TextStyle(fontSize: 13))),
          DataCell(Text(p.workflow.isEmpty ? '—' : p.workflow, style: const TextStyle(fontSize: 13))),
          DataCell(Text(p.location.isEmpty ? '—' : p.location, style: const TextStyle(fontSize: 13))),
          DataCell(Text(_formatDate(p.plannedStart), style: const TextStyle(fontSize: 13))),
          DataCell(Text(_formatDate(p.plannedEnd), style: const TextStyle(fontSize: 13))),
          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
            Tooltip(message: 'View',
                child: InkWell(onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _PermitViewScreen(permit: p, service: widget.service))),
                    child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.visibility_outlined, size: 13, color: Color(0xFF1677FF)),
                          SizedBox(width: 3), Text('View', style: TextStyle(fontSize: 10, color: Color(0xFF1677FF)))
                        ])))),
            Tooltip(message: 'Edit',
                child: InkWell(onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _PermitReviewScreen(permit: p, service: widget.service))).then((_) => _load()),
                    child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.edit_outlined, size: 13, color: Color(0xFF1677FF)),
                          SizedBox(width: 3), Text('Edit', style: TextStyle(fontSize: 10, color: Color(0xFF1677FF)))
                        ])))),
            Tooltip(message: 'Download',
                child: InkWell(onTap: () async {
                  try {
                    final completePermit = await widget.service.permit(p.id);
                    final bytes = await PtwPdfService.generate(completePermit);
                    final number = completePermit.number.isEmpty ? '${completePermit.id}' : completePermit.number;
                    await Printing.sharePdf(bytes: Uint8List.fromList(bytes), filename: 'PTW-$number.pdf');
                  } on ApiException catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
                    child: const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.download_outlined, size: 13, color: Color(0xFF1677FF)),
                          SizedBox(width: 3), Text('Download', style: TextStyle(fontSize: 10, color: Color(0xFF1677FF)))
                        ])))),
            if (_canDelete(p))
              Tooltip(
                  message: 'Delete',
                  child: InkWell(
                      onTap: () => _confirmDelete([p]),
                      child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: Icon(Icons.delete_outline,
                              size: 15, color: Colors.red)))),
          ])),
        ])).toList());
  }

  Widget _statusTag(String status) {
    final color = _statusColor(status);
    final colorMap = {
      'default': const Color(0xFF8C8C8C),
      'processing': const Color(0xFF1677FF),
      'success': const Color(0xFF52C41A),
      'warning': const Color(0xFFFA8C16),
      'error': const Color(0xFFFF4D4F),
      'purple': const Color(0xFF722ED1),
    };
    final bgColor = colorMap[color] ?? const Color(0xFF8C8C8C);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: bgColor.withValues(alpha: 0.1),
            border: Border.all(color: bgColor.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(4)),
        child: Text(status.replaceAll('_', ' ').toUpperCase(),
            style: TextStyle(fontSize: 10, color: bgColor, fontWeight: FontWeight.w600)));
  }

  String _formatDate(String date) {
    if (date.isEmpty) return '—';
    return date.replaceFirst('T', ' ').split('.').first;
  }
}


/// Read-only permit form used by the View action. Workflow actions belong only
/// to the Edit route; viewing an approved permit must never re-open signing.
class _PermitViewScreen extends StatefulWidget {
  const _PermitViewScreen({required this.permit, required this.service});
  final PtwPermit permit;
  final PtwService service;

  @override
  State<_PermitViewScreen> createState() => _PermitViewScreenState();
}

class _PermitViewScreenState extends State<_PermitViewScreen> {
  PtwPermit? loadedPermit;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final permit = await widget.service.permit(widget.permit.id);
      if (mounted) setState(() => loadedPermit = permit);
    } on ApiException {
      // The permit from the list remains a safe read-only fallback.
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _value(String value) => value.trim().isEmpty ? '—' : value;

  Future<void> _exportPdf(PtwPermit permit) async {
    try {
      final completePermit = await widget.service.permit(permit.id);
      final bytes = await PtwPdfService.generate(completePermit);
      final number = completePermit.number.isEmpty
          ? '${completePermit.id}'
          : completePermit.number;
      await Printing.sharePdf(
          bytes: Uint8List.fromList(bytes), filename: 'PTW-$number.pdf');
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _printPreview(PtwPermit permit) async {
    try {
      final completePermit = await widget.service.permit(permit.id);
      final bytes = await PtwPdfService.generate(completePermit);
      await Printing.layoutPdf(
          onLayout: (_) async => Uint8List.fromList(bytes));
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  bool _completed(PtwPermit permit) {
    final value = [permit.status, permit.workflow, permit.approvalStatus]
        .join(' ')
        .toLowerCase();
    return value.contains('approved') || value.contains('completed');
  }

  @override
  Widget build(BuildContext context) {
    final permit = loadedPermit ?? widget.permit;
    final fields = permit.formData.entries
        .where((entry) => entry.value != null && '${entry.value}'.trim().isNotEmpty)
        .toList();
    return Scaffold(
        appBar: AppBar(
            title: Text(permit.number.isEmpty ? 'Permit details' : permit.number),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context)),
            actions: [
              IconButton(
                  tooltip: 'Export PDF',
                  icon: const Icon(Icons.download_outlined),
                  onPressed: () => _exportPdf(permit)),
              IconButton(
                  tooltip: 'Print preview',
                  icon: const Icon(Icons.print_outlined),
                  onPressed: () => _printPreview(permit))
            ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Permit ${_value(permit.number)}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(_value(permit.type),
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          if (loading) const LinearProgressIndicator(),
          _statusSummary(permit),
          _section('PTW Details', _details(permit, fields)),
          _section('Risk Assessment', _details(permit, const [], keys: const [
            'likelihood', 'severity', 'risk_score', 'risk_level', 'assessment_completed', 'assessment_reference'
          ])),
          _section('Hazard Identification', _details(permit, const [], keys: const [
            'hazards', 'other_hazards', 'template_risk_factors'
          ])),
          _section('Control Measures', _details(permit, const [], keys: const [
            'control_measures', 'special_instructions', 'isolation_details', 'emergency_procedure'
          ])),
          _section('PPE Requirements', _details(permit, const [], keys: const ['ppe_requirements'])),
          _section('Safety Checklist', _details(permit, const [], keys: const ['safety_checklist'])),
          _section('Personnel', _details(permit, const [], keys: const [
            'issuer', 'receiver', 'supervisor', 'contractor'
          ])),
          _section('Documentation', _details(permit, const [], keys: const ['attachments'])),
          _section('Approval Workflow', _workflow(permit)),
          _section('Approval History', const Padding(
              padding: EdgeInsets.all(10), child: Text('No additional workflow history available.'))),
          _section('Digital Signatures', _signatureCards(permit)),
        ]));
  }

  String _displayFieldLabel(String key) => key
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  Widget _statusSummary(PtwPermit permit) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: LayoutBuilder(builder: (_, box) {
        final tileWidth = box.maxWidth < 700 ? box.maxWidth / 2 - 6 : box.maxWidth / 4 - 9;
        return Wrap(spacing: 12, runSpacing: 10, children: [
          _statusTile('Requestor Status', 'Submitted', tileWidth),
          _statusTile('Verification Status', _value(permit.verifierStatus), tileWidth),
          _statusTile('Approval Status', _value(permit.approvalStatus), tileWidth),
          _statusTile('Acceptance Status', _value(permit.status), tileWidth),
        ]);
      }));

  Widget _statusTile(String label, String value, double width) => Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        const SizedBox(height: 5),
        _statusChip(value)
      ]));

  Widget _statusChip(String value) {
    final complete = value.toLowerCase().contains('approved') ||
        value.toLowerCase().contains('verified') ||
        value.toLowerCase().contains('submitted');
    return Text(value,
        style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: complete ? const Color(0xFF16A34A) : const Color(0xFFD97706)));
  }

  Widget _section(String title, Widget content) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFD9E0EA)),
          borderRadius: BorderRadius.circular(4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: const BoxDecoration(color: Color(0xFFF8FAFC)),
            child: Text('⌄  $title',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
        Padding(padding: const EdgeInsets.all(10), child: content)
      ]));

  Widget _details(PtwPermit permit, List<MapEntry<String, dynamic>> allFields,
      {List<String>? keys}) {
    final source = <String, dynamic>{
      ...permit.formData,
      'permit_number': permit.number,
      'permit_type': permit.type,
      'status': permit.status,
      'location': permit.location,
      'planned_start': permit.plannedStart,
      'planned_end': permit.plannedEnd,
    };
    final entries = keys == null
        ? allFields.where((entry) => !const {
              'permit_number', 'permit_type', 'status', 'location', 'planned_start', 'planned_end'
            }.contains(entry.key)).toList()
        : keys.map((key) => MapEntry(key, source[key])).toList();
    final base = keys == null
        ? <MapEntry<String, dynamic>>[
            MapEntry('permit_number', permit.number),
            MapEntry('permit_type', permit.type),
            MapEntry('location', permit.location),
            MapEntry('planned_start', permit.plannedStart),
            MapEntry('planned_end', permit.plannedEnd),
            MapEntry('status', permit.status),
            ...entries,
          ]
        : entries;
    return Table(
        border: TableBorder.all(color: const Color(0xFFE5E7EB)),
        columnWidths: const {0: FlexColumnWidth(1), 1: FlexColumnWidth(2)},
        children: [
          for (final entry in base)
            TableRow(children: [
              Padding(padding: const EdgeInsets.all(8), child: Text(_displayFieldLabel(entry.key), style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
              Padding(padding: const EdgeInsets.all(8), child: Text(_dynamicValue(entry.value), style: const TextStyle(fontSize: 12))),
            ])
        ]);
  }

  String _dynamicValue(dynamic value) {
    if (value == null || '$value'.trim().isEmpty || '$value' == 'null') return '—';
    if (value is Iterable) return value.join(', ');
    if (value is Map) return value.entries.map((entry) => '${entry.key}: ${entry.value}').join(', ');
    return '$value';
  }

  Widget _workflow(PtwPermit permit) => Table(
      border: TableBorder.all(color: const Color(0xFFE5E7EB)),
      columnWidths: const {0: FlexColumnWidth(1), 1: FlexColumnWidth(2)},
      children: [
        _workflowRow('Requestor', permit.requestor),
        _workflowRow('Verifier', permit.verifier),
        _workflowRow('Verifier Status', _value(permit.verifierStatus)),
        _workflowRow('Approver', permit.approver),
        _workflowRow('Approver Type', _value(permit.approverType)),
        _workflowRow('Approval Status', _value(permit.approvalStatus)),
        _workflowRow('Current Workflow Stage', _value(permit.workflow)),
      ]);

  TableRow _workflowRow(String label, String value) => TableRow(children: [
        Padding(padding: const EdgeInsets.all(8), child: Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
        Padding(padding: const EdgeInsets.all(8), child: Text(value, style: const TextStyle(fontSize: 12)))
      ]);

  Widget _signatureCards(PtwPermit permit) => LayoutBuilder(builder: (_, box) {
        final width = box.maxWidth < 720 ? box.maxWidth : (box.maxWidth - 24) / 3;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          _signature('Requestor', permit.requestor, width),
          _signature('Verifier', permit.verifier, width),
          _signature('Approver', permit.approver, width),
        ]);
      });

  Widget _signature(String role, String name, double width) => SizedBox(
      width: width,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(role, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        DigitalSignatureCard(
            user: null,
            signatoryName: name,
            useLoginNameWhenEmpty: false,
            action: 'PTW $role signature',
            signedAt: DateTime.now())
      ]));

  Widget _field(String label, String value) => SizedBox(
      width: 245,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(fontSize: 13))
      ]));

  Widget _signer(String role, String name, String status) => Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(children: [
        SizedBox(width: 85, child: Text(role)),
        Expanded(child: Text(_value(name))),
        Text(status, style: const TextStyle(fontSize: 12, color: Color(0xFF475569)))
      ]));
}

class _PermitReviewScreen extends StatefulWidget {
  const _PermitReviewScreen({required this.permit, required this.service});
  final PtwPermit permit;
  final PtwService service;

  @override
  State<_PermitReviewScreen> createState() => _PermitReviewScreenState();
}

class _PermitReviewScreenState extends State<_PermitReviewScreen> {
  PtwPermit? loadedPermit;
  bool loadingPermit = true;
  String method = 'digital';
  String approverType = 'Client';
  int? approverId;
  List<Map<String, dynamic>> approvers = const [];
  bool loadingApprovers = false;
  bool confirmed = true;
  bool submitting = false;
  final comments = TextEditingController();
  PlatformFile? uploadedSignature;

  @override
  void initState() {
    super.initState();
    _loadPermit();
  }

  Future<void> _loadPermit() async {
    try {
      final permit = await widget.service.permit(widget.permit.id);
      if (mounted) setState(() => loadedPermit = permit);
    } on ApiException {
      // The list result is still enough to show the verifier workflow if a
      // tenant does not expose the individual-permit route.
    } finally {
      if (!mounted) return;
      setState(() => loadingPermit = false);
      // Only a verifier assigns the next-stage approver.  Once the permit is
      // awaiting approval, the assigned approver signs it directly.
      if (!_isApprovalStage(loadedPermit ?? widget.permit)) {
        _loadApprovers();
      }
    }
  }

  /// Returns true only when the verifier has already signed and the permit
  /// is now waiting for the approver. At the verification stage the verifier
  /// must select an approver, so this must NOT return true prematurely.
  bool _isApprovalStage(PtwPermit permit) {
    final vs = permit.verifierStatus.toLowerCase().trim();
    final wf = permit.workflow.toLowerCase().trim();
    // Verifier has completed their step.
    if (vs == 'verified' || vs == 'approved' || vs == 'completed') return true;
    // Workflow is explicitly at the approver step (exact known values).
    if (wf == 'pending_approval' || wf == 'awaiting_approval' ||
        wf == 'approval_pending' || wf == 'approver_review') {
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    comments.dispose();
    super.dispose();
  }

  Future<void> _loadApprovers() async {
    final previousApproverId = approverId;
    setState(() {
      loadingApprovers = true;
      approvers = const [];
    });
    try {
      final projectId = context.read<AuthProvider>().project?.id ??
          context.read<AuthProvider>().user?.projectId;
      final users = await widget.service.eligibleVerifiers(
          approverType.toLowerCase(), projectId);
      if (!mounted) return;
      setState(() {
        approvers = users;
        if (previousApproverId != null &&
            users.any((user) => _userId(user) == previousApproverId)) {
          approverId = previousApproverId;
        } else {
          approverId = null;
        }
      });
    } on ApiException {
      // The empty selector remains usable when the directory is unavailable.
    } finally {
      if (mounted) setState(() => loadingApprovers = false);
    }
  }

  Future<void> _signCurrentStage() async {
    final permit = loadedPermit ?? widget.permit;
    final isApprovalStage = _isApprovalStage(permit);
    if (!confirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Confirm your electronic signature first.')));
      return;
    }
    if (!isApprovalStage && approverId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Select an approver before verifying.')));
      return;
    }
    if (method == 'upload' && uploadedSignature?.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Choose a signature image or PDF before signing.')));
      return;
    }
    setState(() => submitting = true);
    try {
      final user = context.read<AuthProvider>().user;
      final signerName = user?.name.trim().isNotEmpty == true ? user!.name : user?.email ?? '';
      final signatureType = isApprovalStage ? 'approver' : 'verifier';

      final payload = buildAddSignaturePayload(
        signerName: signerName,
        signatureType: signatureType,
        comments: comments.text.trim(),
        approverType: isApprovalStage ? null : approverType,
        approverId: isApprovalStage ? null : approverId,
      );
      if (method == 'upload') {
        final file = uploadedSignature!;
        await widget.service.addUploadedSignature(widget.permit.id,
            bytes: file.bytes!, filename: file.name,
            fields: payload.map((k, v) => MapEntry(k, '$v')));
      } else {
        await widget.service.addSignature(widget.permit.id, payload);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isApprovalStage
              ? 'Permit approved and signed.'
              : 'Permit verified and signed.')));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _pickSignatureFile() async {
    final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'pdf'],
        withData: true);
    final file = result?.files.singleOrNull;
    if (file == null || !mounted) return;
    if (file.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The selected file could not be read. Please try again.')));
      return;
    }
    setState(() => uploadedSignature = file);
  }

  String _userLabel(Map<String, dynamic> user) =>
      '${user['full_name'] ?? user['name'] ?? user['username'] ?? user['email'] ?? 'Approver'}'
      ' — ${user['role_label'] ?? user['role'] ?? approverType}';

  int? _userId(Map<String, dynamic> user) =>
      user['id'] is num ? (user['id'] as num).toInt() : int.tryParse('${user['id']}');

  @override
  Widget build(BuildContext context) {
    final permit = loadedPermit ?? widget.permit;
    final isApprovalStage = _isApprovalStage(permit);
    final user = context.read<AuthProvider>().user;
    return Scaffold(
        appBar: AppBar(
            title: Text(permit.number.isEmpty ? 'Permit review' : permit.number),
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Permit to Work', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (loadingPermit)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()))
          else
            _permitFormPreview(permit),
          const SizedBox(height: 20),
          Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF91CAFF)),
                  borderRadius: BorderRadius.circular(7)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isApprovalStage ? 'Approver Signing' : 'Verifier Signing',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const Divider(height: 18),
                const Text('Signature Method', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Wrap(children: [
                  _method('upload', 'Upload Signature'),
                  _method('generate', 'Generate Signature'),
                  _method('digital', 'Digital Signature'),
                ]),
                if (method == 'upload') ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                      onPressed: submitting ? null : _pickSignatureFile,
                      icon: const Icon(Icons.upload_file_outlined, size: 16),
                      label: Text(uploadedSignature == null
                          ? 'Upload Signature'
                          : 'Change Signature File')),
                  if (uploadedSignature != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(uploadedSignature!.name,
                            style: const TextStyle(fontSize: 12))),
                  const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Supported formats: PNG, JPG, JPEG, PDF.',
                          style: TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)))),
                ],
                if (method != 'upload') ...[
                  const SizedBox(height: 12),
                  if (!isApprovalStage)
                    LayoutBuilder(builder: (_, box) {
                      final fields = Row(children: [
                        Expanded(child: _approverTypeField()),
                        const SizedBox(width: 12),
                        Expanded(child: _approverField()),
                      ]);
                      return box.maxWidth < 620
                          ? Column(children: [_approverTypeField(), const SizedBox(height: 12), _approverField()])
                          : fields;
                    }),
                  const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text('Official digital signature block generated from your profile name.',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
                  const SizedBox(height: 10),
                  Text(isApprovalStage
                      ? 'Approver Digital Signature Preview'
                      : 'Verifier Digital Signature Preview',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  DigitalSignatureCard(
                      user: user,
                      action: isApprovalStage ? 'PTW approval' : 'PTW verification',
                      signedAt: DateTime.now()),
                ],
                CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: confirmed,
                    onChanged: (value) => setState(() => confirmed = value ?? false),
                    title: Text(
                        isApprovalStage
                            ? 'I confirm this represents my electronic signature for this PTW approval.'
                            : 'I confirm this represents my electronic signature for this PTW verification.',
                        style: const TextStyle(fontSize: 11))),
                TextField(
                    controller: comments,
                    maxLines: 3,
                    decoration: InputDecoration(
                        hintText: isApprovalStage
                            ? 'Approver comments'
                            : 'Verifier comments')),
                const SizedBox(height: 10),
                Row(children: [
                  OutlinedButton.icon(
                      onPressed: () => setState(() {
                            comments.clear();
                            approverId = null;
                            uploadedSignature = null;
                            confirmed = false;
                          }),
                      icon: const Icon(Icons.close, size: 14),
                      label: const Text('Clear')),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                      onPressed: submitting ? null : _signCurrentStage,
                      icon: const Icon(Icons.draw_outlined, size: 14),
                      label: Text(submitting
                          ? 'Signing...'
                          : isApprovalStage
                              ? 'Approve & Sign'
                              : 'Verify & Sign')),
                ]),
              ])),
        ]));
  }

  Widget _method(String value, String label) => SizedBox(
      width: 145,
      child: RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: value,
          groupValue: method,
          onChanged: (v) => setState(() {
                method = v!;
                if (method != 'upload') uploadedSignature = null;
              }),
          title: Text(label, style: const TextStyle(fontSize: 11))));

  Widget _approverTypeField() => DropdownButtonFormField<String>(
      initialValue: approverType,
      decoration: const InputDecoration(labelText: 'Approver Type *'),
      items: const ['Client', 'EPC'].map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
      onChanged: loadingApprovers ? null : (type) { if (type != null) setState(() => approverType = type); _loadApprovers(); });

  Widget _approverField() => DropdownButtonFormField<int>(
      initialValue: approverId,
      isExpanded: true,
      decoration: InputDecoration(labelText: 'Select Approver *', suffixIcon: loadingApprovers ? const Padding(padding: EdgeInsets.all(12), child: SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2))) : null),
      hint: const Text('Select approver for final approval'),
      items: approvers
          .where((user) => _userId(user) != null)
          .map((user) => DropdownMenuItem<int>(
              value: _userId(user)!,
              child: Text(_userLabel(user), overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: loadingApprovers ? null : (value) => setState(() => approverId = value));

  Widget _permitFormPreview(PtwPermit permit) {
    final submittedFields = permit.formData.entries
        .where((entry) => entry.value != null && '${entry.value}'.trim().isNotEmpty)
        .toList();
    final fields = submittedFields.isEmpty
        ? <MapEntry<String, dynamic>>[
            MapEntry('permit_number', permit.number),
            MapEntry('permit_type', permit.type),
            MapEntry('location', permit.location),
            MapEntry('planned_start', permit.plannedStart),
            MapEntry('planned_end', permit.plannedEnd),
          ]
        : submittedFields;
    return Container(
        constraints: const BoxConstraints(maxWidth: 760),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black87),
            borderRadius: BorderRadius.circular(2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Text('PERMIT TO WORK', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          const Divider(color: Colors.black87),
          Wrap(spacing: 12, runSpacing: 8, children: [
            _info('Permit number', permit.number),
            _info('Permit type', permit.type),
            _info('Status', permit.status),
            _info('Location', permit.location),
            _info('Planned start', permit.plannedStart),
            _info('Planned end', permit.plannedEnd),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: Colors.black87)),
          const Text('Submitted permit details', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
              spacing: 10,
              runSpacing: 10,
              children: fields
                  .map((entry) => _formField(_fieldLabel(entry.key), _fieldValue(entry.value)))
                  .toList()),
        ]));
  }

  String _fieldLabel(String key) => key
      .replaceAll('_', ' ')
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  String _fieldValue(dynamic value) {
    if (value is Iterable) return value.join(', ');
    if (value is Map) return value.entries.map((e) => '${_fieldLabel('${e.key}')}: ${_fieldValue(e.value)}').join(', ');
    return '$value';
  }

  Widget _formField(String label, String value) => SizedBox(
      width: 225,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        const SizedBox(height: 3),
        Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 30),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(border: Border.all(color: const Color(0xFF9CA3AF))),
            child: Text(value, style: const TextStyle(fontSize: 11))),
      ]));

  Widget _info(String label, String value) => SizedBox(width: 210, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))), Text(value.isEmpty ? '—' : value, style: const TextStyle(fontWeight: FontWeight.w600))]));
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 220,
      child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.inbox_outlined, size: 38, color: Color(0xFFCBD5E1)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center)
      ])));
}

class DynamicPtwForm extends StatefulWidget {
  const DynamicPtwForm(
      {super.key,
      required this.template,
      required this.permitTypes,
      required this.permitNumber,
      required this.service,
      required this.onCancel,
      required this.onCreated});
  final PtwTemplate template;
  final List<PtwPermitType> permitTypes;
  final String permitNumber;
  final PtwService service;
  final VoidCallback onCancel;
  final VoidCallback onCreated;
  @override
  State<DynamicPtwForm> createState() => _DynamicPtwFormState();
}

class _SelectionCard extends StatelessWidget {
  const _SelectionCard({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          const TextSpan(text: '* ', style: TextStyle(color: Colors.red)),
          TextSpan(text: label)
        ])),
        const SizedBox(height: 8),
        child,
      ]));
}

class _DynamicPtwFormState extends State<DynamicPtwForm> {
  final formKey = GlobalKey<FormState>();
  final values = <String, dynamic>{};
  final controllers = <String, TextEditingController>{};
  bool saving = false;
  String? error;
  PtwPermitType? selectedPermitType;
  String? verifierType;
  int? verifierId;
  List<Map<String, dynamic>>? verifierUsers = const [];
  bool? loadingVerifiers = false;

  @override
  void initState() {
    super.initState();
    for (final field in widget.template.sections.expand((s) => s.fields)) {
      values[field.key] = field.defaultValue;
      controllers[field.key] =
          TextEditingController(text: field.defaultValue?.toString() ?? '');
    }
    if (widget.permitTypes.isNotEmpty) {
      selectedPermitType = widget.permitTypes.firstWhere(
          (type) => type.category == widget.template.type,
          orElse: () => widget.permitTypes.first);
    }
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
      key: formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Create Permit to Work',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text("Using the permit's assigned PTW template",
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(height: 16),
        _SelectionCard(
            label: 'Select PTW Template',
            child: DropdownButtonFormField<PtwTemplate>(
                initialValue: widget.template,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                      value: widget.template,
                      child: Text(
                          '${widget.template.name} v${widget.template.version}'))
                ],
                onChanged: (_) {})),
        const SizedBox(height: 12),
        _SelectionCard(
            label: 'Permit Type',
            child: DropdownButtonFormField<PtwPermitType>(
                initialValue: selectedPermitType,
                isExpanded: true,
                hint: const Text('Select permit type'),
                items: widget.permitTypes
                    .map((type) => DropdownMenuItem(
                        value: type, child: Text(type.name)))
                    .toList(),
                validator: (value) =>
                    value == null ? 'Permit type is required' : null,
                onChanged: (value) =>
                    setState(() => selectedPermitType = value))),
        const SizedBox(height: 12),
        const Align(
            alignment: Alignment.centerLeft,
            child: Text('Permit number is assigned automatically when saved.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
        Align(
            alignment: Alignment.centerLeft,
            child: Text(widget.permitNumber,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1677FF)))),
        const SizedBox(height: 12),
        Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
                onPressed: _smartAutofill,
                icon: const Icon(Icons.autorenew, size: 16),
                label: const Text('Smart Auto-Fill'))),
        const SizedBox(height: 8),
        if (widget.template.pdfUrl != null)
          Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFEFF6FF),
              child: const Text(
                  'Uploaded company PTW format is active. All extracted fields are rendered below.')),
        if (widget.template.sections.isEmpty)
          const _Empty('The assigned template has no renderable sections.'),
        for (final section in widget.template.sections)
          if (!_workflowSection(section))
            Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(section.title,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                          if (section.instructions?.isNotEmpty == true)
                            Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text(section.instructions!,
                                    style: const TextStyle(
                                        color: Color(0xFF64748B)))),
                          const Divider(height: 24),
                          LayoutBuilder(
                              builder: (_, s) =>
                                  Wrap(spacing: 16, runSpacing: 14, children: [
                                    for (final field in section.fields)
                                      SizedBox(
                                          width: s.maxWidth >= 700
                                              ? (s.maxWidth - 16) / 2
                                              : s.maxWidth,
                                          child: fieldWidget(field)),
                                  ])),
                        ]))),
        _workflowCard(),
        if (error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(error!, style: const TextStyle(color: Colors.red))),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(
              onPressed: saving ? null : widget.onCancel,
              child: const Text('Back to List')),
          const SizedBox(width: 8),
          OutlinedButton(
              onPressed: saving ? null : () => submit(true),
              child: const Text('Save as Draft')),
          const SizedBox(width: 8),
          FilledButton(
              onPressed: saving ? null : () => submit(false),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Submit Permit')),
        ]),
        const SizedBox(height: 25),
      ]));

  Widget _workflowCard() {
    final auth = context.read<AuthProvider>();
    final userName = auth.user?.name ?? auth.user?.email ?? 'Current User';
    final signedAt = DateTime.now();
    return Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFF1677FF)),
            borderRadius: BorderRadius.circular(7)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                  color: Color(0xFFE6F4FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(7))),
              child: const Text('Verification & Approval Workflow',
                  style: TextStyle(
                      color: Color(0xFF003EB3),
                      fontWeight: FontWeight.w700))),
          Padding(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: const Color(0xFFE6F4FF),
                        border: Border.all(color: const Color(0xFF91CAFF)),
                        borderRadius: BorderRadius.circular(6)),
                    child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info, color: Color(0xFF1677FF)),
                          SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('System Default Workflow',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w600)),
                                SizedBox(height: 5),
                                Text(
                                    'Verifier is assigned at submission. Approver is assigned by the Verifier during verification. This section is the same for all PTW templates.',
                                    style: TextStyle(fontSize: 12))
                              ]))
                        ])),
                const SizedBox(height: 16),
                Align(
                    alignment: Alignment.centerRight,
                    child: DigitalSignatureCard(
                        user: auth.user,
                        action: 'PTW request submitted',
                        signedAt: signedAt)),
                const SizedBox(height: 12),
                const Text(
                    'The verifier and approver receive their own digital signature, using the account that completes each workflow action.',
                    style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                const SizedBox(height: 16),
                LayoutBuilder(builder: (_, size) {
                  final requestor = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Requestor (You)'),
                        const SizedBox(height: 6),
                        TextFormField(
                            initialValue: userName,
                            readOnly: true,
                            decoration: const InputDecoration(
                                filled: true, fillColor: Color(0xFFF5F5F5))),
                        const SizedBox(height: 4),
                        const Text('Automatically set to the permit creator.',
                            style: TextStyle(
                                fontSize: 10, color: Color(0xFF64748B)))
                      ]);
                  final verifier = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                            initialValue: verifierType,
                            decoration: const InputDecoration(
                                labelText: 'Verifier Type *'),
                            items: const [
                              DropdownMenuItem(value: 'epc', child: Text('EPC')),
                              DropdownMenuItem(
                                  value: 'client', child: Text('Client'))
                            ],
                            validator: (value) => value == null
                                ? 'Please select verifier type'
                                : null,
                            onChanged: loadVerifierUsers),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                            initialValue: verifierId,
                            isExpanded: true,
                            decoration: InputDecoration(
                                labelText: 'Assign Verifier *',
                                suffixIcon: loadingVerifiers == true
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : null),
                            hint: Text(verifierType == null
                                ? 'Select verifier type first'
                                : 'Select verifier'),
                            items: (verifierUsers ?? const [])
                                .map((user) => DropdownMenuItem<int>(
                                    value: int.tryParse('${user['id']}'),
                                    child: Text(
                                        '${user['full_name'] ?? user['name'] ?? user['username'] ?? user['email']} — ${user['role_label'] ?? user['role'] ?? user['admin_type'] ?? verifierType}',
                                        overflow: TextOverflow.ellipsis)))
                                .toList(),
                            validator: (value) => value == null
                                ? 'Please select a verifier'
                                : null,
                            onChanged: loadingVerifiers == true
                                ? null
                                : (value) =>
                                    setState(() => verifierId = value))
                      ]);
                  if (size.maxWidth >= 700) {
                    return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: requestor),
                          const SizedBox(width: 16),
                          Expanded(child: verifier)
                        ]);
                  }
                  return Column(children: [
                    requestor,
                    const SizedBox(height: 16),
                    verifier
                  ]);
                }),
                const SizedBox(height: 18),
                Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: const Color(0xFF141414),
                        borderRadius: BorderRadius.circular(6)),
                    child: const Text(
                        'Workflow: Contractor creates → Verifier verifies → Approver approves → Permit Active. Rejection returns permit to creator.',
                        style: TextStyle(color: Colors.white, fontSize: 11)))
              ]))
        ]));
  }

  Future<void> loadVerifierUsers(String? type) async {
    setState(() {
      verifierType = type;
      verifierId = null;
      verifierUsers = const [];
      error = null;
      loadingVerifiers = type != null;
    });
    if (type == null) return;
    try {
      // The verifier list must follow the project currently selected in the
      // app. A user can have an assigned project that differs from the active
      // project, so using user.projectId here can show the wrong EPC admins.
      final auth = context.read<AuthProvider>();
      final projectId = auth.project?.id ?? auth.user?.projectId;
      if (projectId == null || projectId.isEmpty) {
        if (mounted) {
          setState(() => error = 'Select a project before assigning a verifier.');
        }
        return;
      }
      final users = await widget.service.eligibleVerifiers(type, projectId);
      if (mounted) setState(() => verifierUsers = users);
    } on ApiException catch (exception) {
      if (mounted) {
        setState(() => error = exception.statusCode == 500
            ? 'Unable to load eligible ${type.toUpperCase()} verifiers for the selected project. Please try again later.'
            : exception.message);
      }
    } finally {
      if (mounted) setState(() => loadingVerifiers = false);
    }
  }

  void _smartAutofill() {
    final user = context.read<AuthProvider>().user;
    final now = DateTime.now();
    final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final suggested = <String, String>{
      'project_name': user?.companyName ?? '',
      'company_name': user?.companyName ?? '',
      'contractor_name': user?.companyName ?? '',
      'requested_by': user?.name ?? '',
      'issued_by': user?.name ?? '',
      'requestor': user?.name ?? '',
      'department': user?.department ?? '',
      'designation': user?.designation ?? '',
      'date': date,
      'issue_date': date,
      'planned_date': date,
    };
    var filled = 0;
    for (final entry in suggested.entries) {
      final controller = controllers[entry.key];
      if (controller != null && controller.text.trim().isEmpty && entry.value.isNotEmpty) {
        controller.text = entry.value;
        values[entry.key] = entry.value;
        filled++;
      }
    }
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(filled == 0
            ? 'No matching empty fields were found for auto-fill.'
            : '$filled fields filled from your project profile.')));
  }

  Widget fieldWidget(PtwField field) {
    // These fields are populated by the backend during permit creation or a
    // later workflow step. A required flag in the PDF schema must not prevent
    // the creator from submitting an otherwise complete permit.
    final readonly = ['signature', 'qr', 'auto_number'].contains(field.type);
    final required = field.required && !readonly
        ? (dynamic v) => v == null || '$v'.trim().isEmpty
            ? '${field.label} is required'
            : null
        : null;
    if (field.type == 'checkbox') {
      if (field.options.isEmpty) {
        return CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(field.label),
            value: values[field.key] == true,
            onChanged: (v) => setState(() => values[field.key] = v));
      }
      final selected =
          (values[field.key] as List?)?.map((e) => '$e').toSet() ?? <String>{};
      return InputDecorator(
          decoration: InputDecoration(labelText: field.label),
          child: Wrap(
              spacing: 7,
              children: field.options
                  .map((o) => FilterChip(
                      label: Text(o),
                      selected: selected.contains(o),
                      onSelected: (on) => setState(() {
                            on ? selected.add(o) : selected.remove(o);
                            values[field.key] = selected.toList();
                          })))
                  .toList()));
    }
    if (['dropdown', 'select', 'radio'].contains(field.type) &&
        field.options.isNotEmpty) {
      return DropdownButtonFormField<String>(
          initialValue: values[field.key]?.toString(),
          decoration: InputDecoration(
              labelText: '${field.label}${field.required ? ' *' : ''}'),
          items: field.options
              .map((o) => DropdownMenuItem(value: o, child: Text(o)))
              .toList(),
          validator: required,
          onChanged: (v) => values[field.key] = v);
    }
    final date = ['date', 'datetime'].contains(field.type) ||
        field.key.contains('date') ||
        field.key.contains('valid_');
    final textarea = ['textarea', 'gps_text'].contains(field.type) ||
        field.key.contains('description') ||
        field.key.contains('details') ||
        field.key.contains('activity');
    return TextFormField(
        controller: controllers[field.key],
        readOnly: readonly || date,
        maxLines: textarea ? 3 : 1,
        keyboardType: ['number', 'risk_matrix'].contains(field.type)
            ? TextInputType.number
            : null,
        decoration: InputDecoration(
            labelText: '${field.label}${field.required ? ' *' : ''}',
            suffixIcon:
                date ? const Icon(Icons.calendar_today, size: 16) : null,
            hintText: readonly ? 'Completed during workflow' : null),
        validator: required,
        onTap: date ? () => pickDate(field) : null,
        onChanged: (v) => values[field.key] = v);
  }

  Future<void> pickDate(PtwField field) async {
    final date = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDate: DateTime.now());
    if (date == null) return;

    final includesTime = field.type == 'datetime' ||
        field.key.contains('time') ||
        field.key.contains('valid_');
    final time = includesTime
        ? await showTimePicker(context: context, initialTime: TimeOfDay.now())
        : null;
    if (!mounted || (includesTime && time == null)) return;

    final selected = DateTime(date.year, date.month, date.day,
        time?.hour ?? 0, time?.minute ?? 0);
    final value = _localDateTimeValue(selected);
    values[field.key] = value;
    controllers[field.key]!.text = includesTime ? value : value.split('T').first;
  }

  String _localDateTimeValue(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    final offset = value.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    return '${value.year}-${two(value.month)}-${two(value.day)}T'
        '${two(value.hour)}:${two(value.minute)}:00'
        '$sign${two(offset.inHours.abs())}:${two(offset.inMinutes.abs() % 60)}';
  }

  Future<void> submit(bool draft) async {
    if (!draft && !(formKey.currentState?.validate() ?? false)) {
      setState(() => error = 'Complete the required fields highlighted above before submitting.');
      return;
    }
    if (selectedPermitType == null) {
      setState(() => error = 'Permit type setup is missing.');
      return;
    }
    if (!draft && verifierId == null) {
      formKey.currentState?.validate();
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      for (final entry in controllers.entries) {
        if (entry.value.text.isNotEmpty) values[entry.key] ??= entry.value.text;
      }
      final type = selectedPermitType!;
      final now = DateTime.now();
      final auth = context.read<AuthProvider>();
      final projectId = auth.project?.id ?? auth.user?.projectId;
      final signature = digitalSignaturePayload(
          auth.user,
          draft ? 'PTW saved as draft' : 'PTW submitted',
          now);
      final payload = <String, dynamic>{
        'template': widget.template.id,
        'permit_number': widget.permitNumber,
        if (projectId != null && projectId.isNotEmpty) 'project_id': projectId,
        'form_data': values,
        // The API field is a ChoiceField. Send the choice code (such as
        // `general`), not a permit-type master-data row ID.
        'permit_type': type.category,
        'description': values['work_description'] ??
            values['work_activity'] ??
            values['description'] ??
            widget.template.name,
        'location': values['location'] ??
            values['location_site'] ??
            values['work_area'] ??
            'Not specified',
        'planned_start_time': values['original_valid_from'] ??
            values['valid_from'] ??
            now.toIso8601String(),
        'planned_end_time': values['original_valid_to'] ??
            values['valid_to'] ??
            now.add(const Duration(hours: 8)).toIso8601String(),
        'work_nature': values['work_nature'] ?? 'day',
        'probability': int.tryParse(
                '${values['probability'] ?? values['likelihood'] ?? 1}') ??
            1,
        'severity': int.tryParse('${values['severity'] ?? 1}') ?? 1,
        'control_measures': values['control_measures'] ??
            values['safety_measures'] ??
            'As per assigned PTW template.',
        // The permit API stores this value in a text field, while checkbox
        // fields in the dynamic template are represented as a list in the UI.
        'ppe_requirements': _textValue(values['ppe_requirements']),
        'safety_checklist': <String, bool>{
          for (final e in values.entries)
            if (e.value is bool) e.key: e.value as bool
        },
        'requires_isolation': values['isolation_details'] != null,
        'isolation_details': values['isolation_details'] ?? '',
        // The server assigns the correct workflow status when a permit is
        // submitted. Sending client guesses such as `submitted` or
        // `pending_verification` causes ChoiceField validation failures.
        if (draft) 'status': 'draft',
        if (verifierId != null) 'verifier': verifierId,
        if (verifierId != null) 'verifier_id': verifierId,
        if (verifierType != null) 'verifier_type': verifierType,
        'permit_parameters': {
          'template_id': widget.template.id,
          'form_data': values,
          'creator_digital_signature': signature,
          'workflow_status': draft ? 'Draft' : 'Verification Pending',
          'verification_status': 'pending',
          'approval_status': 'pending',
          'selected_template': {
            'id': widget.template.id,
            'name': widget.template.name,
            'template_type': widget.template.type,
            'version': widget.template.version
          }
        },
      };
      await widget.service.create(payload);
      widget.onCreated();
    } on ApiException catch (e) {
      setState(() => error = e.message);
    } catch (_) {
      setState(() => error = 'Unable to submit the permit. Please try again.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String _textValue(dynamic value) {
    if (value is Iterable) {
      return value
          .map((item) => '$item')
          .where((item) => item.isNotEmpty)
          .join(', ');
    }
    return value?.toString() ?? '';
  }

  bool _workflowSection(PtwSection section) {
    final text = section.title.toLowerCase();
    return [
      'verification workflow',
      'approval workflow',
      'status engine',
      'audit trail'
    ].any(text.contains);
  }
}
