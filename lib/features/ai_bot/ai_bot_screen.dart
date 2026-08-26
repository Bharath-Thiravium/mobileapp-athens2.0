import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

class _ChatMessage {
  const _ChatMessage(this.text, {required this.user});
  final String text;
  final bool user;
}

class AiBotScreen extends StatefulWidget {
  const AiBotScreen({super.key});

  @override
  State<AiBotScreen> createState() => _AiBotScreenState();
}

class _AiBotScreenState extends State<AiBotScreen> {
  static const _welcome =
      "Hello! I'm your EHS AI Assistant. I can help you with PTW procedures, safety requirements, risk assessment, incident reporting, and more.\n\nAsk me anything about workplace safety!";
  static const _questions = [
    'What is a PTW?',
    'Hot work safety requirements',
    'Confined space entry procedure',
    'Electrical LOTO procedure',
    'Working at height safety',
    'PPE selection guide',
  ];

  final input = TextEditingController();
  final scroll = ScrollController();
  final messages = <_ChatMessage>[const _ChatMessage(_welcome, user: false)];
  int? conversationId;
  bool sending = false;
  String? error;

  Future<void> _send([String? suggested]) async {
    final text = (suggested ?? input.text).trim();
    if (text.isEmpty || sending) return;
    input.clear();
    setState(() {
      messages.add(_ChatMessage(text, user: true));
      sending = true;
      error = null;
    });
    _scrollDown();
    try {
      final response = await context.read<AuthProvider>().api.post(
        '/api/gemini/chat/',
        body: {
          'message': text,
          'module': 'ehs_assistant',
          if (conversationId != null) 'conversation_id': conversationId,
        },
      );
      if (response is! Map || response['reply'] == null) {
        throw Exception('Gemini returned an invalid response.');
      }
      if (!mounted) return;
      setState(() {
        messages.add(_ChatMessage(response['reply'].toString(), user: false));
        conversationId = (response['conversation_id'] as num?)?.toInt();
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => sending = false);
      _scrollDown();
    }
  }

  void _clear() {
    setState(() {
      messages
        ..clear()
        ..add(const _ChatMessage(_welcome, user: false));
      conversationId = null;
      error = null;
      input.clear();
    });
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 720;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 34, vertical: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.smart_toy_outlined, color: Color(0xFF168BFF)),
          const SizedBox(width: 9),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('EHS AI Assistant', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text('Powered by Gemini • Workplace safety, PTW, and EHS procedures', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ])),
          TextButton.icon(onPressed: _clear, icon: const Icon(Icons.cleaning_services_outlined, size: 16), label: const Text('Clear')),
        ]),
        const SizedBox(height: 14),
        if (error != null) Container(
          margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(8)),
          child: Text('Gemini error: $error', style: const TextStyle(color: Color(0xFFB91C1C))),
        ),
        Expanded(child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
          child: ListView.builder(
            controller: scroll,
            itemCount: messages.length + (sending ? 1 : 0),
            itemBuilder: (_, index) {
              if (index == messages.length) {
                return const Padding(padding: EdgeInsets.all(10), child: Row(children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 9), Text('Gemini is thinking…')]));
              }
              final message = messages[index];
              return Align(alignment: message.user ? Alignment.centerRight : Alignment.centerLeft, child: Container(
                constraints: const BoxConstraints(maxWidth: 650), margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: message.user ? const Color(0xFF2563EB) : Colors.white, border: Border.all(color: message.user ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(12)),
                child: Text(message.text, style: TextStyle(height: 1.4, color: message.user ? Colors.white : const Color(0xFF1E293B))),
              ));
            },
          ),
        )),
        const SizedBox(height: 9),
        const Text('💡 Quick questions:', style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        const SizedBox(height: 5),
        Wrap(spacing: 6, runSpacing: 5, children: _questions.map((q) => ActionChip(label: Text(q, style: const TextStyle(fontSize: 11, color: Color(0xFF2563EB))), backgroundColor: const Color(0xFFEFF6FF), side: BorderSide.none, onPressed: sending ? null : () => _send(q))).toList()),
        const SizedBox(height: 8),
        TextField(
          controller: input, enabled: !sending, minLines: 1, maxLines: 4,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(hintText: 'Ask about PTW, safety procedures, risk assessment…', border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), suffixIcon: IconButton(onPressed: sending ? null : _send, icon: const Icon(Icons.send))),
        ),
      ]),
    );
  }
}
