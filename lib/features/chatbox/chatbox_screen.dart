import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/domain_models.dart';
import '../../providers/auth_provider.dart';

enum _ChatRole { epc, client, contractor, master, unknown }

_ChatRole _role(String? value) {
  final type = (value ?? '').toLowerCase();
  if (const {'epc', 'epcuser'}.contains(type)) return _ChatRole.epc;
  if (const {'client', 'clientuser', 'client_admin'}.contains(type)) {
    return _ChatRole.client;
  }
  if (const {'contractor', 'contractoruser'}.contains(type)) {
    return _ChatRole.contractor;
  }
  if (const {'master', 'masteradmin', 'master_admin'}.contains(type)) {
    return _ChatRole.master;
  }
  return _ChatRole.unknown;
}

class ChatboxScreen extends StatefulWidget {
  const ChatboxScreen({super.key});

  @override
  State<ChatboxScreen> createState() => _ChatboxScreenState();
}

class _ChatboxScreenState extends State<ChatboxScreen> {
  final search = TextEditingController();
  final message = TextEditingController();
  List<Map<String, dynamic>> contacts = const [];
  List<Map<String, dynamic>> messages = const [];
  Map<String, dynamic>? selected;
  String epcTab = 'client';
  bool loadingContacts = true;
  bool loadingMessages = false;
  bool sending = false;
  String? error;

  AppUser? get currentUser => context.read<AuthProvider>().user;
  _ChatRole get myRole =>
      _role(currentUser?.adminType ?? currentUser?.companyType);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadContacts());
  }

  Future<void> _loadContacts() async {
    setState(() {
      loadingContacts = true;
      selected = null;
      messages = const [];
      error = null;
    });
    try {
      final path = myRole == _ChatRole.epc
          ? '/api/chatbox/users/?type=$epcTab'
          : '/api/chatbox/users/';
      dynamic data = await context.read<AuthProvider>().api.get(path);
      if (data is Map && data['data'] != null) data = data['data'];
      final rows = data is List
          ? data
          : data is Map && data['results'] is List
              ? data['results'] as List
              : const [];
      final allowed = rows
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .where(_isAllowedContact)
          .toList();
      if (mounted) setState(() => contacts = allowed);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loadingContacts = false);
    }
  }

  bool _isAllowedContact(Map<String, dynamic> contact) {
    final other = _role('${contact['admin_type'] ?? ''}');
    return switch (myRole) {
      _ChatRole.epc =>
        epcTab == 'client' ? other == _ChatRole.client : other == _ChatRole.contractor,
      _ChatRole.client || _ChatRole.contractor => other == _ChatRole.epc,
      _ChatRole.master => true,
      _ChatRole.unknown => false,
    };
  }

  Future<void> _selectContact(Map<String, dynamic> contact) async {
    setState(() {
      selected = contact;
      loadingMessages = true;
      messages = const [];
      error = null;
    });
    try {
      dynamic data = await context
          .read<AuthProvider>()
          .api
          .get('/api/chatbox/messages/', query: {'userId': '${contact['id']}'});
      final rows = data is List
          ? data
          : data is Map && data['results'] is List
              ? data['results'] as List
              : const [];
      if (mounted) {
        setState(() => messages = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
            .reversed
            .toList());
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loadingMessages = false);
    }
  }

  Future<void> _send() async {
    final contact = selected;
    final content = message.text.trim();
    if (contact == null || content.isEmpty || sending) return;
    if (!_isAllowedContact(contact)) {
      setState(() => error = 'Communication with this role is not allowed.');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final response = await context
          .read<AuthProvider>()
          .api
          .post('/api/chatbox/messages/', body: {
        'userId': contact['id'],
        'receiver': contact['id'],
        'content': content,
      });
      message.clear();
      if (mounted) {
        setState(() {
          if (response is Map) {
            messages = [...messages, Map<String, dynamic>.from(response)];
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 720;
    if (myRole == _ChatRole.unknown) {
      return const Center(
          child: Text('Chat is unavailable because the account role is missing.'));
    }
    return Padding(
      padding: EdgeInsets.all(narrow ? 8 : 18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: narrow && selected != null
            ? _conversation(showBack: true)
            : Row(children: [
                SizedBox(width: narrow ? double.infinity : 280, child: _people()),
                if (!narrow) ...[
                  const VerticalDivider(width: 1),
                  Expanded(child: _conversation()),
                ],
              ]),
      ),
    );
  }

  Widget _people() {
    final query = search.text.trim().toLowerCase();
    final visible = contacts.where((contact) {
      final text = [
        contact['name'],
        contact['username'],
        contact['company_name'],
      ].join(' ').toLowerCase();
      return query.isEmpty || text.contains(query);
    }).toList();
    final heading = myRole == _ChatRole.epc
        ? 'Chat with ${epcTab == 'client' ? 'Client' : 'Contractor'}'
        : 'Chat with EPC';
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          const Icon(Icons.people_outline, size: 17, color: Color(0xFF2563EB)),
          const SizedBox(width: 7),
          Text(heading, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
      if (myRole == _ChatRole.epc)
        Row(children: [
          _tab('client', 'Client', Icons.business_outlined),
          _tab('contractor', 'Contractor', Icons.handyman_outlined),
        ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'Search people...',
            prefixIcon: Icon(Icons.search, size: 18),
          ),
        ),
      ),
      Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          border: Border.all(color: const Color(0xFF86EFAC)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text('$heading contacts only',
            style: const TextStyle(fontSize: 10, color: Color(0xFF15803D))),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: loadingContacts
            ? const Center(child: CircularProgressIndicator())
            : visible.isEmpty
                ? const Center(child: Text('No contacts found'))
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (_, index) => _contactTile(visible[index]),
                  ),
      ),
    ]);
  }

  Widget _tab(String value, String label, IconData icon) => Expanded(
        child: InkWell(
          onTap: () {
            if (epcTab == value) return;
            setState(() => epcTab = value);
            _loadContacts();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: epcTab == value ? const Color(0xFFEFF6FF) : null,
              border: Border(
                  bottom: BorderSide(
                      width: 2,
                      color: epcTab == value
                          ? const Color(0xFF2563EB)
                          : Colors.transparent)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 15),
              const SizedBox(width: 5),
              Text(label, style: const TextStyle(fontSize: 11)),
            ]),
          ),
        ),
      );

  Widget _contactTile(Map<String, dynamic> contact) {
    final name = '${contact['name'] ?? contact['username'] ?? 'User'}';
    final active = selected?['id'] == contact['id'];
    return Material(
      color: Colors.transparent,
      child: ListTile(
        selected: active,
        selectedTileColor: const Color(0xFFEFF6FF),
        leading: CircleAvatar(child: Text(name[0].toUpperCase())),
        title: Text(name, style: const TextStyle(fontSize: 12)),
        subtitle: Text(_roleLabel('${contact['admin_type'] ?? ''}'),
            style: const TextStyle(fontSize: 9, color: Color(0xFF2563EB))),
        onTap: () => _selectContact(contact),
      ),
    );
  }

  Widget _conversation({bool showBack = false}) {
    final contact = selected;
    if (contact == null) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.forum_outlined, size: 58, color: Color(0xFFCBD5E1)),
          SizedBox(height: 10),
          Text('Select a contact to start chatting',
              style: TextStyle(color: Color(0xFF64748B))),
        ]),
      );
    }
    final name = '${contact['name'] ?? contact['username'] ?? 'User'}';
    return Column(children: [
      Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0)))),
        child: Row(children: [
          if (showBack)
            IconButton(
                onPressed: () => setState(() => selected = null),
                icon: const Icon(Icons.arrow_back)),
          CircleAvatar(radius: 17, child: Text(name[0].toUpperCase())),
          const SizedBox(width: 9),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(_roleLabel('${contact['admin_type'] ?? ''}'),
                  style: const TextStyle(fontSize: 9, color: Color(0xFF2563EB))),
            ],
          ),
        ]),
      ),
      if (error != null)
        Container(
          width: double.infinity,
          color: const Color(0xFFFEF2F2),
          padding: const EdgeInsets.all(8),
          child: Text(error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFFB91C1C))),
        ),
      Expanded(
        child: loadingMessages
            ? const Center(child: CircularProgressIndicator())
            : messages.isEmpty
                ? const Center(child: Text('No messages yet. Say hello!'))
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: messages.length,
                    itemBuilder: (_, index) => _messageBubble(messages[index]),
                  ),
      ),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: message,
              minLines: 1,
              maxLines: 4,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                  isDense: true, hintText: 'Type a message...'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
              onPressed: sending ? null : _send,
              icon: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send, size: 18)),
        ]),
      ),
    ]);
  }

  Widget _messageBubble(Map<String, dynamic> item) {
    final senderId = item['sender_id'] ??
        (item['sender'] is Map ? item['sender']['id'] : item['sender']);
    final mine = '$senderId' == currentUser?.id;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF2563EB) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text('${item['content'] ?? ''}',
            style: TextStyle(color: mine ? Colors.white : const Color(0xFF1E293B))),
      ),
    );
  }

  String _roleLabel(String value) => switch (_role(value)) {
        _ChatRole.epc => 'EPC',
        _ChatRole.client => 'Client',
        _ChatRole.contractor => 'Contractor',
        _ChatRole.master => 'Master Admin',
        _ChatRole.unknown => value,
      };

  @override
  void dispose() {
    search.dispose();
    message.dispose();
    super.dispose();
  }
}
