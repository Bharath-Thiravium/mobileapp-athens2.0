import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

class _Language {
  const _Language(this.code, this.name);
  final String code;
  final String name;
}

const _languages = [
  _Language('en', 'English'),
  _Language('ta', 'Tamil'),
  _Language('hi', 'Hindi'),
  _Language('ml', 'Malayalam'),
  _Language('te', 'Telugu'),
  _Language('kn', 'Kannada'),
  _Language('bn', 'Bengali'),
  _Language('mr', 'Marathi'),
  _Language('gu', 'Gujarati'),
  _Language('pa', 'Punjabi'),
  _Language('ur', 'Urdu'),
  _Language('es', 'Spanish'),
  _Language('fr', 'French'),
  _Language('de', 'German'),
  _Language('zh', 'Chinese'),
  _Language('ja', 'Japanese'),
  _Language('ko', 'Korean'),
  _Language('ar', 'Arabic'),
  _Language('ru', 'Russian'),
  _Language('pt', 'Portuguese'),
  _Language('it', 'Italian'),
  _Language('ms', 'Malay'),
  _Language('id', 'Indonesian'),
];

class VoiceTranslatorScreen extends StatefulWidget {
  const VoiceTranslatorScreen({super.key});

  @override
  State<VoiceTranslatorScreen> createState() => _VoiceTranslatorScreenState();
}

class _VoiceTranslatorScreenState extends State<VoiceTranslatorScreen> {
  final input = TextEditingController();
  String from = 'en';
  String to = 'ta';
  String translation = '';
  String? error;
  String? engine;
  double? confidence;
  bool translating = false;
  bool copied = false;

  String _name(String code) =>
      _languages.firstWhere((language) => language.code == code).name;

  Future<void> _translate() async {
    final text = input.text.trim();
    if (text.isEmpty || translating) return;
    if (from == to) {
      setState(() {
        translation = text;
        error = null;
        engine = 'passthrough';
        confidence = 1;
      });
      return;
    }
    setState(() {
      translating = true;
      error = null;
    });
    try {
      final response = await context
          .read<AuthProvider>()
          .api
          .post('/api/voice-translator/translate/', body: {
        'text': text,
        'from': from,
        'to': to,
        'context': 'general',
      });
      if (response is! Map || response['translatedText'] == null) {
        throw Exception('The server returned an invalid translation response.');
      }
      if (mounted) {
        setState(() {
          translation = '${response['translatedText']}';
          engine = response['engine']?.toString();
          confidence = (response['confidence'] as num?)?.toDouble();
        });
      }
    } catch (_) {
      // The tenant API may rely on third-party engines that occasionally
      // return 500 errors. Keep the translator useful while they recover.
      final fallback = await _fallbackTranslate(text);
      if (!mounted) return;
      if (fallback != null) {
        setState(() {
          translation = fallback;
          engine = 'translation fallback';
          confidence = null;
        });
      } else {
        setState(() => error =
            'Translation is temporarily unavailable. Please try again shortly.');
      }
    } finally {
      if (mounted) setState(() => translating = false);
    }
  }

  Future<String?> _fallbackTranslate(String text) async {
    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': from,
        'tl': to,
        'dt': 't',
        'q': text,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data is! List || data.isEmpty || data.first is! List) return null;
      final translated = (data.first as List)
          .whereType<List>()
          .map((part) => part.isEmpty ? '' : '${part.first ?? ''}')
          .join();
      return translated.trim().isEmpty ? null : translated;
    } catch (_) {
      return null;
    }
  }

  void _swap() {
    setState(() {
      final previousFrom = from;
      from = to;
      to = previousFrom;
      final previousInput = input.text;
      input.text = translation;
      translation = previousInput;
      error = null;
    });
  }

  Future<void> _copy() async {
    if (translation.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: translation));
    if (!mounted) return;
    setState(() => copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => copied = false);
    });
  }

  void _speakNotice() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text(
          'Browser microphone speech input requires the web speech bridge. You can type text and translate now.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 760;
    return ListView(
      padding: EdgeInsets.symmetric(
          horizontal: narrow ? 14 : 34, vertical: narrow ? 18 : 28),
      children: [
        const Row(children: [
          Icon(Icons.translate, color: Color(0xFF168BFF)),
          SizedBox(width: 9),
          Text('Voice Translator',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 3),
        const Text('Speak or type in any language — get instant translation',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        if (error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              border: Border.all(color: const Color(0xFFFCA5A5)),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(error!,
                style: const TextStyle(color: Color(0xFFB91C1C))),
          ),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _panel(),
          child: narrow
              ? Column(children: [
                  _selector('FROM', from, (value) => setState(() => from = value)),
                  IconButton(
                      tooltip: 'Swap languages',
                      onPressed: _swap,
                      icon: const Icon(Icons.swap_vert)),
                  _selector('TO', to, (value) => setState(() => to = value)),
                ])
              : Row(children: [
                  Expanded(
                      child: _selector('FROM', from,
                          (value) => setState(() => from = value))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
                    child: IconButton.outlined(
                        tooltip: 'Swap languages',
                        onPressed: _swap,
                        icon: const Icon(Icons.swap_horiz, size: 18)),
                  ),
                  Expanded(
                      child: _selector(
                          'TO', to, (value) => setState(() => to = value))),
                ]),
        ),
        const SizedBox(height: 14),
        if (narrow)
          Column(children: [
            _inputPanel(),
            const SizedBox(height: 14),
            _outputPanel(),
          ])
        else
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _inputPanel()),
              const SizedBox(width: 14),
              Expanded(child: _outputPanel()),
            ]),
          ),
      ],
    );
  }

  Widget _selector(String label, String value, ValueChanged<String> changed) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          key: ValueKey('$label-$value'),
          initialValue: value,
          isExpanded: true,
          items: _languages
              .map((language) => DropdownMenuItem(
                  value: language.code, child: Text(language.name)))
              .toList(),
          onChanged: (selected) {
            if (selected != null) changed(selected);
          },
          decoration: const InputDecoration(isDense: true),
        ),
      ]);

  Widget _inputPanel() => Container(
        decoration: _panel(),
        child: Column(children: [
          _panelHeader(
            language: _name(from),
            color: const Color(0xFF2563EB),
            title: 'Input',
            actions: [
              OutlinedButton.icon(
                  onPressed: _speakNotice,
                  icon: const Icon(Icons.mic_none, size: 16),
                  label: const Text('Speak')),
              if (input.text.isNotEmpty)
                IconButton(
                    tooltip: 'Clear',
                    onPressed: () => setState(() {
                          input.clear();
                          translation = '';
                        }),
                    icon: const Icon(Icons.clear, size: 18)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: input,
                minLines: 7,
                maxLines: 10,
                maxLength: 2000,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    alignLabelWithHint: true,
                    hintText: 'Type or speak in ${_name(from)}...'),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed:
                      input.text.trim().isEmpty || translating ? null : _translate,
                  icon: translating
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.translate, size: 16),
                  label: Text(translating ? 'Translating...' : 'Translate'),
                ),
              ),
            ]),
          ),
        ]),
      );

  Widget _outputPanel() => Container(
        decoration: _panel(),
        child: Column(children: [
          _panelHeader(
            language: _name(to),
            color: const Color(0xFF65A30D),
            title: 'Translation',
            actions: translation.isEmpty
                ? const []
                : [
                    IconButton(
                        tooltip: copied ? 'Copied!' : 'Copy translation',
                        onPressed: _copy,
                        icon: Icon(copied ? Icons.check : Icons.copy, size: 18)),
                  ],
          ),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 245),
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: translating
                ? const Center(child: CircularProgressIndicator())
                : Text(
                    translation.isEmpty
                        ? 'Translation will appear here...'
                        : translation,
                    style: TextStyle(
                      fontSize: 15,
                      color: translation.isEmpty
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF1E293B),
                    ),
                  ),
          ),
          if (translation.isNotEmpty && (engine != null || confidence != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  [
                    if (engine != null) 'Engine: $engine',
                    if (confidence != null)
                      'Confidence: ${(confidence! * 100).round()}%',
                  ].join('  •  '),
                  style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                ),
              ),
            ),
        ]),
      );

  Widget _panelHeader({
    required String language,
    required Color color,
    required String title,
    required List<Widget> actions,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0)))),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
                color: color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(5)),
            child: Text(language, style: TextStyle(fontSize: 10, color: color)),
          ),
          const SizedBox(width: 7),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const Spacer(),
          ...actions,
        ]),
      );

  BoxDecoration _panel() => BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(12),
      );

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }
}
