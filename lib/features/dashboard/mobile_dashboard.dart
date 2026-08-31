import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/domain_models.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';
import '../ptw/ptw_screen.dart';
import '../incident/incident_screen.dart';
import '../safety_observation/safety_observation_screen.dart';
import '../quality/quality_screen.dart';
import '../inspection/inspection_screen.dart';
import '../training/training_screen.dart';
import '../tbt/tbt_screen.dart';
import '../ergon/ergon_screen.dart';
import '../workforce/workforce_screen.dart';
import '../mom/mom_screen.dart';
import '../chatbox/chatbox_screen.dart';
import '../voice_translator/voice_translator_screen.dart';
import '../ai_bot/ai_bot_screen.dart';
import '../company_profile/company_profile_screen.dart';

const canvas = Color(0xFFF8FAFC);
const border = Color(0xFFE2E8F0);
const muted = Color(0xFF64748B);
const primary = Color(0xFF633CF0);

class MobileDashboard extends StatefulWidget {
  const MobileDashboard({
    super.key,
    required this.darkMode,
    required this.onToggleTheme,
  });

  final bool darkMode;
  final VoidCallback onToggleTheme;
  @override
  State<MobileDashboard> createState() => _MobileDashboardState();
}

class _MobileDashboardState extends State<MobileDashboard> {
  AppModule? selected;
  bool assistantOpen = false;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final desktop = MediaQuery.sizeOf(context).width >= 850;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: desktop
          ? null
          : Drawer(
              child: Sidebar(
                  auth: auth, select: choose, selectedCode: selected?.code)),
      floatingActionButton: FloatingActionButton.small(
          backgroundColor: const Color(0xFF4F46E5),
          foregroundColor: Colors.white,
          onPressed: () => setState(() => assistantOpen = !assistantOpen),
          child: const Icon(Icons.smart_toy_outlined)),
      body: SafeArea(
          child: Stack(children: [
        Column(children: [
        Header(
          auth: auth,
          mobile: !desktop,
          darkMode: widget.darkMode,
          onToggleTheme: widget.onToggleTheme,
        ),
        Expanded(
            child: Row(children: [
          if (desktop)
            SizedBox(
                width: 190,
                child: Sidebar(
                    auth: auth, select: choose, selectedCode: selected?.code)),
          Expanded(
              child: selected == null
                  ? DashboardBody(auth: auth, open: choose)
                  : selected!.code == 'ptw'
                      ? PtwScreen(onBack: () => setState(() => selected = null))
                      : selected!.code == 'incident'
                          ? const IncidentScreen()
                          : selected!.code == 'safety'
                              ? const SafetyObservationScreen()
                              : selected!.code == 'quality'
                                  ? const QualityScreen()
                                  : selected!.code == 'inspection'
                                      ? InspectionScreen(
                                          onBack: () =>
                                              setState(() => selected = null))
                                      : selected!.code == 'training'
                                          ? const TrainingScreen()
                                          : selected!.code == 'tbt'
                                              ? const TbtScreen()
                                              : selected!.code == 'ergon'
                                                  ? const ErgonScreen()
                                                  : selected!.code ==
                                                          'workforce'
                                                      ? const WorkforceScreen()
                                                      : selected!.code == 'mom'
                                                          ? const MomScreen()
                                                          : selected!.code ==
                                                                  'chatbox'
                                                              ? const ChatboxScreen()
                                                              : selected!.code ==
                                                                      'voice_translator'
                                                                  ? const VoiceTranslatorScreen()
                                                                  : selected!.code ==
                                                                          'ai_bot'
                                                                      ? const AiBotScreen()
                                                                      : selected!.code ==
                                                                              'company_profile'
                                                                          ? const CompanyProfileScreen()
                                                                          : ModuleView(
                                                                              module: selected!,
                                                                              back: () => setState(() => selected = null))),
        ])),
        ]),
        if (assistantOpen)
          Positioned(
              right: 14,
              bottom: 14,
              child: _ContextAssistant(
                  moduleCode: selected?.code,
                  onClose: () => setState(() => assistantOpen = false))),
      ])),
    );
  }

  void choose(AppModule? module) {
    const coreRoutes = {
      'ptw',
      'incident',
      'safety',
      'quality',
      'inspection',
      'training',
      'tbt',
      'ergon',
      'workforce',
      'mom',
      'chatbox',
      'voice_translator',
      'ai_bot',
      'company_profile'
    };
    if (module != null &&
        !coreRoutes.contains(module.code) &&
        !context
            .read<AuthProvider>()
            .modules
            .any((m) => m.code == module.code)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("You don't have permission to access this module.")));
      return;
    }
    setState(() => selected = module);
  }
}

class _AssistantProfile {
  const _AssistantProfile(this.name, this.greeting, this.questions);
  final String name;
  final String greeting;
  final List<String> questions;
}

class _ContextAssistant extends StatefulWidget {
  const _ContextAssistant({required this.moduleCode, required this.onClose});
  final String? moduleCode;
  final VoidCallback onClose;
  @override
  State<_ContextAssistant> createState() => _ContextAssistantState();
}

class _ContextAssistantState extends State<_ContextAssistant> {
  final input = TextEditingController();
  String? asked;

  _AssistantProfile get profile => _profiles[widget.moduleCode] ?? _profiles['default']!;
  static const _profiles = <String, _AssistantProfile>{
    'default': _AssistantProfile('Athens AI', "Hello! I'm Athens AI. How can I help you?", ['What can Athens AI help with?', 'Show my assigned tasks', 'Explain the project dashboard']),
    'ptw': _AssistantProfile('PTW Assistant', "Hello! I'm Athens AI. I'm in PTW Assistant mode. How can I help?", ['What PPE is needed for hot work?', 'How to fill a confined space permit?', 'What are LOTO requirements?']),
    'incident': _AssistantProfile('Incident Assistant', "Hello! I'm Athens AI. I'm in Incident Assistant mode. How can I help?", ['How to investigate a near miss?', 'What are immediate response steps?', 'When should I report to regulator?']),
    'mom': _AssistantProfile('MoM Assistant', "Hello! I'm Athens AI. I'm in MoM Assistant mode. How can I help?", ['How do I schedule a meeting?', 'How do participants mark attendance?', 'How do I complete a meeting?']),
    'safety': _AssistantProfile('Safety Assistant', "Hello! I'm Athens AI. I'm in Safety Observation mode. How can I help?", ['How do I report an unsafe condition?', 'How is severity calculated?', 'How do I close an observation?']),
    'quality': _AssistantProfile('Quality Assistant', "Hello! I'm Athens AI. I'm in Quality Assistant mode. How can I help?", ['How do I create an NCR?', 'When should I start RCA?', 'How do I verify a fixing?']),
    'workforce': _AssistantProfile('Workforce Assistant', "Hello! I'm Athens AI. I'm in Workforce Assistant mode. How can I help?", ['How do I clock out?', 'How do I request leave?', 'How do I approve attendance?']),
  };

  @override
  void dispose() { input.dispose(); super.dispose(); }

  void ask(String value) {
    if (value.trim().isEmpty) return;
    setState(() { asked = value.trim(); input.clear(); });
  }

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 272,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 9), decoration: const BoxDecoration(color: Color(0xFF073873), borderRadius: BorderRadius.vertical(top: Radius.circular(11))), child: Row(children: [const Icon(Icons.smart_toy_outlined, color: Color(0xFF7DD3FC), size: 16), const SizedBox(width: 7), Expanded(child: Text(p.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))), const Icon(Icons.calendar_month_outlined, color: Colors.white70, size: 15), const SizedBox(width: 8), const Icon(Icons.minimize, color: Colors.white70, size: 15), const SizedBox(width: 8), InkWell(onTap: widget.onClose, child: const Icon(Icons.close, color: Colors.white70, size: 15))])),
          Padding(
            padding: const EdgeInsets.all(9),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(9)),
                child: Text(p.greeting, style: const TextStyle(fontSize: 10, color: Color(0xFF334155))),
              ),
              if (asked != null)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(7)),
                      child: Text(asked!, style: const TextStyle(fontSize: 9, color: Color(0xFF1D4ED8))),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: p.questions.map((q) => InkWell(
                  onTap: () => ask(q),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFD1D5DB)), borderRadius: BorderRadius.circular(12)),
                    child: Text(q, style: const TextStyle(fontSize: 8, color: Color(0xFF475569))),
                  ),
                )).toList(),
              ),
            ]),
          ),
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(7), child: Row(children: [Expanded(child: SizedBox(height: 29, child: TextField(controller: input, onSubmitted: ask, style: const TextStyle(fontSize: 10), decoration: InputDecoration(hintText: 'Ask Athens AI...', hintStyle: const TextStyle(fontSize: 10), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFCBD5E1))))))), const SizedBox(width: 6), IconButton(onPressed: () => ask(input.text), icon: const Icon(Icons.send_outlined, size: 16), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 27, height: 27))])),
        ]),
      ),
    );
  }
}

class Header extends StatelessWidget {
  const Header({
    super.key,
    required this.auth,
    required this.mobile,
    required this.darkMode,
    required this.onToggleTheme,
  });
  final AuthProvider auth;
  final bool mobile;
  final bool darkMode;
  final VoidCallback onToggleTheme;
  @override
  Widget build(BuildContext context) => Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
            boxShadow: const [BoxShadow(color: Color(0x0B0F172A), blurRadius: 12)]),
        child: Row(children: [
          if (mobile)
            Builder(
                builder: (context) => IconButton(
                    onPressed: Scaffold.of(context).openDrawer,
                    icon: const Icon(Icons.menu))),
          const AthensLogo(size: 33),
          const SizedBox(width: 9),
          const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ATHENS 2.0',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                Text('Athena Solution',
                    style: TextStyle(fontSize: 8, color: muted)),
              ]),
          const Spacer(),
          if (MediaQuery.sizeOf(context).width >= 850) ...[
            Container(
              width: 96,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFF1F5F9)),
                borderRadius: BorderRadius.circular(20),
              ),
              child:
                  CompanyLogo(company: auth.company, size: 28, compact: true),
            ),
            const Spacer(),
          ],
          IconButton(
              tooltip: darkMode ? 'Use light mode' : 'Use dark mode',
              onPressed: onToggleTheme,
              icon: Icon(
                  darkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 17,
                  color: muted)),
          IconButton(
              onPressed: () => notifications(context),
              icon: Badge(
                  isLabelVisible: auth.notifications.any((n) => !n.read),
                  child: const Icon(Icons.notifications_none,
                      size: 18, color: muted))),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'logout') auth.logout();
              if (v == 'change_password') {
                showDialog<void>(
                  context: context,
                  builder: (_) => _ChangePasswordDialog(auth: auth),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'change_password',
                child: Row(children: [
                  Icon(Icons.lock_outline, size: 16),
                  SizedBox(width: 10),
                  Text('Change Password'),
                ]),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(children: [
                  Icon(Icons.logout, size: 16, color: Colors.red),
                  SizedBox(width: 10),
                  Text('Logout', style: TextStyle(color: Colors.red)),
                ]),
              ),
            ],
            child: Row(children: [
              CircleAvatar(
                  radius: 15,
                  backgroundColor: const Color(0xFF1593A8),
                  child: Text((auth.user?.name ?? 'U')[0].toUpperCase(),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 11))),
              if (MediaQuery.sizeOf(context).width >= 550) ...[
                const SizedBox(width: 8),
                Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(auth.user?.name ?? 'User',
                          style: const TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w600)),
                      Text(
                          auth.user?.role == UserRole.projectAdmin
                              ? 'Project Admin'
                              : 'Project User',
                          style: const TextStyle(fontSize: 8, color: muted)),
                    ]),
              ],
            ]),
          ),
        ]),
      );

  void notifications(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
              child: ListView(padding: const EdgeInsets.all(18), children: [
            const Text('Notifications',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (auth.notifications.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: Text('No notifications'))),
            for (final n in auth.notifications)
              ListTile(title: Text(n.title), subtitle: Text(n.message)),
          ])));
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.auth});
  final AuthProvider auth;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.auth.auth.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
        confirmPassword: _confirm.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully.')),
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to change the password. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Change Password'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _formKey,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                const SizedBox(height: 10),
              ],
              _passwordField(_current, 'Current password'),
              const SizedBox(height: 12),
              _passwordField(_next, 'New password', validator: (value) => (value?.length ?? 0) < 8 ? 'Use at least 8 characters' : null),
              const SizedBox(height: 12),
              _passwordField(_confirm, 'Confirm new password', validator: (value) => value != _next.text ? 'Passwords do not match' : null),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Changing...' : 'Change Password')),
        ],
      );

  Widget _passwordField(TextEditingController controller, String label, {String? Function(String?)? validator}) => TextFormField(
        controller: controller,
        obscureText: _obscure,
        validator: validator ?? (value) => (value?.isEmpty ?? true) ? '$label is required' : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      );
}

class CompanyLogo extends StatelessWidget {
  const CompanyLogo(
      {super.key,
      required this.company,
      required this.size,
      this.compact = false});
  final CompanyDetails? company;
  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final raw = company?.logoUrl?.trim() ?? '';
    final url = raw.isEmpty
        ? ''
        : raw.startsWith('http')
            ? raw
            : '${ApiConstants.baseUrl}${raw.startsWith('/') ? '' : '/'}$raw';
    final fallback = AthensLogo(size: size);
    if (url.isEmpty) return fallback;
    // /media/ files on the backend have no CORS headers. On Flutter Web the
    // fetch is blocked by the browser. Render the fallback immediately.
    if (kIsWeb && url.contains('/media/')) return fallback;
    return SizedBox(
        width: compact ? double.infinity : size,
        height: size,
        child: Image.network(url,
            fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback));
  }
}

class AthensLogo extends StatelessWidget {
  const AthensLogo({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(8),
        ),
        // The browser dev server exposes this source asset at `/assets/...`.
        // Loading it directly avoids Flutter Web resolving the asset key as
        // `/assets/assets/...`, which returns 404 and renders a crossed image.
        child: Image.network(Uri.base.resolve('/assets/athens_logo.jpeg').toString(),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.account_balance_outlined)),
      );
}

class Sidebar extends StatefulWidget {
  const Sidebar(
      {super.key,
      required this.auth,
      required this.select,
      required this.selectedCode});
  final AuthProvider auth;
  final ValueChanged<AppModule?> select;
  final String? selectedCode;

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final ScrollController _navigationScrollController = ScrollController();

  @override
  void dispose() {
    _navigationScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const coreItems = [
      NavItem('Dashboard', 'Overview and metrics', Icons.grid_view_outlined),
      NavItem('PTW', 'Permit to Work', Icons.description_outlined,
          AppModule(code: 'ptw', name: 'PTW')),
      NavItem(
          'Incident Management',
          'Report and track incidents',
          Icons.warning_amber_outlined,
          AppModule(code: 'incident', name: 'Incident Management')),
      NavItem(
          'Safety Observation',
          'Safety observations',
          Icons.visibility_outlined,
          AppModule(code: 'safety', name: 'Safety Observation')),
      NavItem('Quality', 'Quality management', Icons.check_box_outlined,
          AppModule(code: 'quality', name: 'Quality')),
      NavItem('Inspection', 'Inspection management', Icons.assignment_outlined,
          AppModule(code: 'inspection', name: 'Inspection')),
      NavItem('Training', 'Induction & Job Training', Icons.menu_book_outlined,
          AppModule(code: 'training', name: 'Training')),
      NavItem('TBT', 'Tool Box Talk', Icons.chat_bubble_outline,
          AppModule(code: 'tbt', name: 'TBT')),
      NavItem('ERGON', 'Operations & Finance', Icons.bolt_outlined,
          AppModule(code: 'ergon', name: 'ERGON')),
      NavItem('Workforce', 'HR & Attendance', Icons.people_outline,
          AppModule(code: 'workforce', name: 'Workforce')),
      NavItem('MOM', 'Minutes of Meeting', Icons.description_outlined,
          AppModule(code: 'mom', name: 'MOM')),
      NavItem('Chatbox', 'Team communication', Icons.chat_bubble_outline,
          AppModule(code: 'chatbox', name: 'Chatbox')),
      NavItem('Voice Translator', 'Multi-language support', Icons.mic_none,
          AppModule(code: 'voice_translator', name: 'Voice Translator')),
      NavItem('AI Bot', 'AI assistance', Icons.smart_toy_outlined,
          AppModule(code: 'ai_bot', name: 'AI Bot')),
      NavItem(
          'Company Profile',
          'Edit company and identity details',
          Icons.business_outlined,
          AppModule(code: 'company_profile', name: 'Company Profile')),
    ];
    // Preserve the complete familiar navigation and append any modules the
    // web API has enabled for this project without creating duplicates.
    final knownCodes = coreItems
        .map((item) => item.module?.code)
        .whereType<String>()
        .toSet();
    // ergon_* and workforce_* sub-modules are rendered inside their parent
    // screens — exclude them from the top-level sidebar entirely.
    const subModulePrefixes = ['ergon_', 'workforce_'];
    final items = [
      ...coreItems,
      ...widget.auth.modules
          .where((m) => !knownCodes.contains(m.code))
          .where((m) => !subModulePrefixes.any((p) => m.code.startsWith(p)))
          .map((m) => NavItem(m.name, description(m.code), icon(m.code), m)),
    ];
    return Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          const Padding(
              padding: EdgeInsets.all(13),
              child: Row(children: [
                AthensLogo(size: 33),
                SizedBox(width: 9),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Navigation',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w800)),
                      Text('Project Portal',
                          style: TextStyle(fontSize: 8, color: muted)),
                    ])),
              ])),
          Expanded(
              child: Scrollbar(
                  controller: _navigationScrollController,
                  thumbVisibility: true,
                  child: ListView.builder(
                  controller: _navigationScrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    final active = item.module?.code.toLowerCase() ==
                            widget.selectedCode?.toLowerCase() ||
                        (item.module == null && widget.selectedCode == null);
                    return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => widget.select(item.module),
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 9),
                              decoration: BoxDecoration(
                                  gradient: active
                                      ? const LinearGradient(colors: [
                                          Color(0xFF5146E5),
                                          Color(0xFF7C2FF4)
                                        ])
                                      : null,
                                  borderRadius: BorderRadius.circular(9)),
                              child: Row(children: [
                                Container(
                                    width: 28,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: active ? Colors.white24 : canvas,
                                        borderRadius: BorderRadius.circular(7)),
                                    child: Icon(item.icon,
                                        size: 15,
                                        color: active ? Colors.white : muted)),
                                const SizedBox(width: 9),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(item.label,
                                          maxLines: 2,
                                          style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: active
                                                  ? Colors.white
                                                  : const Color(0xFF1E293B))),
                                      Text(item.subtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 7.5,
                                              color: active
                                                  ? Colors.white70
                                                  : muted)),
                                    ])),
                              ])),
                        ));
                  }))),
        ]));
  }
}

class DashboardBody extends StatelessWidget {
  const DashboardBody({super.key, required this.auth, required this.open});
  final AuthProvider auth;
  final ValueChanged<AppModule?> open;
  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: auth.refresh,
      child: LayoutBuilder(builder: (_, size) {
        final desktop = size.maxWidth >= 760;
        final columns = desktop
            ? 4
            : size.maxWidth >= 560
                ? 2
                : 1;
        final gap = 16.0;
        final cardWidth =
            (size.maxWidth - (desktop ? 48 : 32) - gap * (columns - 1)) /
                columns;
        return Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1085),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Welcome(name: auth.user?.name ?? 'User'),
                  const SizedBox(height: 16),
                  Wrap(spacing: gap, runSpacing: gap, children: [
                    SizedBox(
                        width: cardWidth,
                        child: const StatCard(
                            '45',
                            'Total Tasks',
                            '32 completed',
                            Icons.checklist,
                            Color(0xFF0EA5E9),
                            '↗ 12%')),
                    SizedBox(
                        width: cardWidth,
                        child: const StatCard(
                            '10',
                            'Pending Tasks',
                            '3 overdue',
                            Icons.schedule,
                            Color(0xFFF59E0B),
                            null)),
                    SizedBox(
                        width: cardWidth,
                        child: const StatCard(
                            '94.4%',
                            'Attendance Rate',
                            '85 present today',
                            Icons.person_search_outlined,
                            Color(0xFF10B981),
                            '↗ 5%')),
                    SizedBox(
                        width: cardWidth,
                        child: const StatCard(
                            '3',
                            'Active Projects',
                            '12 completed',
                            Icons.bar_chart,
                            Color(0xFF7C3AED),
                            null)),
                  ]),
                  const SizedBox(height: 16),
                  if (desktop)
                    const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: Activities()),
                          SizedBox(width: 16),
                          Expanded(child: QuickActions()),
                        ])
                  else
                    const Column(children: [
                      Activities(),
                      SizedBox(height: 16),
                      QuickActions()
                    ]),
                  const SizedBox(height: 16),
                  const TaskOverview(),
                ])));
      }));
}

class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Good Morning'
        : now.hour < 18
            ? 'Good Afternoon'
            : 'Good Evening';
    return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            gradient:
                const LinearGradient(colors: [Color(0xFFF0F5FF), Colors.white]),
            border: Border.all(color: const Color(0xFFB8CCFF)),
            borderRadius: BorderRadius.circular(13)),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('$greeting, $name!',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text("Here's what's happening with your projects today",
                    style: TextStyle(fontSize: 9, color: muted)),
              ])),
          if (MediaQuery.sizeOf(context).width >= 600)
            Text(
                '${weekdays[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}, ${now.year}',
                style: const TextStyle(fontSize: 8, color: muted)),
        ]));
  }
}

class StatCard extends StatelessWidget {
  const StatCard(
      this.value, this.title, this.subtitle, this.icon, this.color, this.trend,
      {super.key});
  final String value, title, subtitle;
  final IconData icon;
  final Color color;
  final String? trend;
  @override
  Widget build(BuildContext context) => Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: Colors.white, size: 17)),
          if (trend != null)
            Text(trend!,
                style: const TextStyle(fontSize: 8, color: Color(0xFF059669))),
        ]),
        const SizedBox(height: 15),
        Text(value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        Text(title,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        Text(subtitle, style: const TextStyle(fontSize: 8, color: muted)),
      ]));
}

class Activities extends StatelessWidget {
  const Activities({super.key});
  @override
  Widget build(BuildContext context) => Panel(
          child: Column(children: [
        const SectionTitle(
            'Recent Activities', 'View All', Icons.monitor_heart_outlined),
        const SizedBox(height: 10),
        for (final a in const [
          ('Task completed: Safety inspection', 'John Doe • 2 hours ago'),
          ('Attendance marked', 'Jane Smith • 3 hours ago'),
          ('Leave request approved', 'Mike Johnson • 5 hours ago')
        ])
          ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                  radius: 13,
                  backgroundColor: Color(0xFFEEF2FF),
                  child: Icon(Icons.monitor_heart, size: 12, color: primary)),
              title: Text(a.$1,
                  style: const TextStyle(
                      fontSize: 9, fontWeight: FontWeight.w600)),
              subtitle: Text(a.$2,
                  style: const TextStyle(fontSize: 7, color: muted))),
      ]));
}

class QuickActions extends StatelessWidget {
  const QuickActions({super.key});
  @override
  Widget build(BuildContext context) => Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Quick Actions',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        for (final a in const [
          ('View Tasks', Icons.checklist),
          ('Daily Planner', Icons.calendar_today_outlined),
          ('Attendance', Icons.person_search_outlined)
        ])
          Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                  color: canvas, borderRadius: BorderRadius.circular(7)),
              child: Row(children: [
                Icon(a.$2, size: 13, color: muted),
                const SizedBox(width: 9),
                Expanded(
                    child: Text(a.$1,
                        style: const TextStyle(
                            fontSize: 9, fontWeight: FontWeight.w600))),
                const Icon(Icons.arrow_forward, size: 11, color: muted)
              ])),
      ]));
}

class TaskOverview extends StatelessWidget {
  const TaskOverview({super.key});
  @override
  Widget build(BuildContext context) => Panel(
          child: Column(children: [
        const SectionTitle('Task Overview', 'View All Tasks', null),
        const SizedBox(height: 12),
        LayoutBuilder(
            builder: (_, s) => Wrap(spacing: 10, runSpacing: 10, children: [
                  Overview('Completed', '32', Icons.check_circle_outline,
                      const Color(0xFF059669), s.maxWidth),
                  Overview('Pending', '10', Icons.schedule,
                      const Color(0xFFD97706), s.maxWidth),
                  Overview('Overdue', '3', Icons.error_outline,
                      const Color(0xFFDC2626), s.maxWidth),
                ])),
      ]));
}

class Overview extends StatelessWidget {
  const Overview(this.label, this.value, this.icon, this.color, this.width,
      {super.key});
  final String label, value;
  final IconData icon;
  final Color color;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
      width: width >= 650 ? (width - 20) / 3 : width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          border: Border.all(color: color.withValues(alpha: .2)),
          borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 7),
        Text(label,
            style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(value,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: color))
      ]));
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, this.action, this.icon, {super.key});
  final String title, action;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Row(children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: muted),
          const SizedBox(width: 7)
        ],
        Text(title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const Spacer(),
        Text(action,
            style: const TextStyle(fontSize: 8, color: Color(0xFF4F46E5))),
      ]);
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(10)),
          child: child));
}

class ModuleView extends StatelessWidget {
  const ModuleView({super.key, required this.module, required this.back});
  final AppModule module;
  final VoidCallback back;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          IconButton(onPressed: back, icon: const Icon(Icons.arrow_back)),
          Text(module.name,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))
        ]),
        const SizedBox(height: 15),
        Panel(
            child: Padding(
                padding: const EdgeInsets.all(30),
                child: Text('${module.name} mobile workflow',
                    textAlign: TextAlign.center))),
      ]);
}

class NavItem {
  const NavItem(this.label, this.subtitle, this.icon, [this.module]);
  final String label, subtitle;
  final IconData icon;
  final AppModule? module;
}

IconData icon(String code) => switch (code) {
      'ptw' => Icons.description_outlined,
      'incident' => Icons.warning_amber_outlined,
      'safety' => Icons.visibility_outlined,
      'training' => Icons.menu_book_outlined,
      'workforce_attendance' => Icons.calendar_month_outlined,
      'workforce_profile' => Icons.people_outline,
      'workforce_leave' => Icons.assignment_outlined,
      _ => Icons.bolt_outlined,
    };

String description(String code) => switch (code) {
      'ptw' => 'Permit to Work',
      'incident' => 'Report and track incidents',
      'safety' => 'Safety observations',
      'training' => 'Induction & Job Training',
      'ergon_tasks' => 'Create and manage tasks',
      'ergon_planner' => 'Daily task execution',
      'workforce_attendance' => 'Track attendance',
      'workforce_profile' => 'Employee profiles',
      'workforce_leave' => 'Leave requests',
      _ => 'Operations & Finance',
    };

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];
const months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];
