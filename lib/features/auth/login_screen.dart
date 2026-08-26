import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final email = _emailController.text.trim();
    try {
      final ok = await context
          .read<AuthProvider>()
          .login(email, _passwordController.text);
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = ok ? null : context.read<AuthProvider>().error;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Something went wrong. Please try again later.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF11172E),
              Color(0xFF271653),
              Color(0xFF62158B),
              Color(0xFF17172D),
            ],
            stops: [0, .28, .68, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 820;
              final login = _LoginCard(
                formKey: _formKey,
                emailController: _emailController,
                passwordController: _passwordController,
                obscure: _obscure,
                loading: _loading,
                error: _error,
                onTogglePassword: () => setState(() => _obscure = !_obscure),
                onSignIn: _signIn,
              );

              return SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  desktop ? 42 : 18,
                  desktop ? 28 : 20,
                  desktop ? 42 : 18,
                  24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - (desktop ? 52 : 40)),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: desktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Expanded(child: _MarketingPanel()),
                                const SizedBox(width: 58),
                                SizedBox(width: 360, child: login),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const _MobileBrand(),
                                const SizedBox(height: 22),
                                ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 410),
                                    child: login),
                                const SizedBox(height: 22),
                                const _FeatureStrip(),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MarketingPanel extends StatelessWidget {
  const _MarketingPanel();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Logo(),
            SizedBox(height: 28),
            Text(
              'Next-Gen',
              style: TextStyle(
                color: Colors.white,
                fontSize: 42,
                height: .95,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
              ),
            ),
            Text(
              'EHS Platform',
              style: TextStyle(
                color: Color(0xFF9B7FF6),
                fontSize: 42,
                height: 1.15,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
              ),
            ),
            SizedBox(height: 14),
            Text(
              'Unified workspace for Environment, Health, Safety, Quality &\nSustainability',
              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.5),
            ),
            SizedBox(height: 28),
            _FeatureStrip(),
            SizedBox(height: 26),
            Row(
              children: [
                Icon(Icons.language, color: Color(0xFF9CA3AF), size: 16),
                SizedBox(width: 9),
                Text(
                  'Trusted by 500+ organizations',
                  style: TextStyle(color: Color(0xFFC4B5FD), fontSize: 13),
                ),
              ],
            ),
          ],
        ),
      );
}

class _MobileBrand extends StatelessWidget {
  const _MobileBrand();

  @override
  Widget build(BuildContext context) => const Column(
        children: [
          _Logo(centered: true),
          SizedBox(height: 17),
          Text(
            'Next-Gen EHS Platform',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800),
          ),
        ],
      );
}

class _Logo extends StatelessWidget {
  const _Logo({this.centered = false});
  final bool centered;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment:
            centered ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF4F7DF7), Color(0xFF7C3AED)]),
              borderRadius: BorderRadius.circular(11),
              boxShadow: const [
                BoxShadow(color: Color(0x557C3AED), blurRadius: 20)
              ],
            ),
            child: const Text(
              'A',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ATHENS 2.0',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2),
              ),
              Text(
                'Enterprise Platform',
                style: TextStyle(color: Color(0xFF7DD3FC), fontSize: 11),
              ),
            ],
          ),
        ],
      );
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.obscure,
    required this.loading,
    required this.error,
    required this.onTogglePassword,
    required this.onSignIn,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscure;
  final bool loading;
  final String? error;
  final VoidCallback onTogglePassword;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width >= 700 ? 22 : 16,
            23,
            MediaQuery.sizeOf(context).width >= 700 ? 22 : 16,
            18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .14),
          border: Border.all(color: Colors.white.withValues(alpha: .25)),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
                color: Color(0x660F172A),
                blurRadius: 55,
                offset: Offset(0, 24)),
          ],
        ),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x335B7CFA),
                    border: Border.all(color: Colors.white24),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined,
                          size: 14, color: Color(0xFF93C5FD)),
                      SizedBox(width: 6),
                      Text('Secure Access',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 15),
              const Text('Welcome Back',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Sign in to your workspace',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFE5E7EB), fontSize: 12)),
              const SizedBox(height: 24),
              if (error != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(9)),
                  child: Text(error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Color(0xFFFECACA), fontSize: 11)),
                ),
                const SizedBox(height: 14),
              ],
              const _FieldLabel('Login Email'),
              const SizedBox(height: 7),
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: _fieldDecoration(
                  hint: 'Email, username, or employee ID',
                  icon: Icons.mail_outline,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Login credential is required'
                    : null,
              ),
              const SizedBox(height: 6),
              const Text(
                'Use the Login Email from the downloaded credentials. Names alone can repeat across companies.',
                style: TextStyle(
                    color: Color(0xFFD1D5DB), fontSize: 8.5, height: 1.25),
              ),
              const SizedBox(height: 13),
              const _FieldLabel('Password'),
              const SizedBox(height: 7),
              TextFormField(
                controller: passwordController,
                obscureText: obscure,
                onFieldSubmitted: (_) => onSignIn(),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: _fieldDecoration(
                  hint: 'Enter password',
                  icon: Icons.lock_outline,
                  suffix: IconButton(
                    onPressed: onTogglePassword,
                    icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 17,
                        color: const Color(0xFF94A3B8)),
                  ),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Password is required'
                    : null,
              ),
              const SizedBox(height: 16),
              Container(
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF9333EA)]),
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: const [
                    BoxShadow(color: Color(0x559333EA), blurRadius: 16)
                  ],
                ),
                child: TextButton(
                  onPressed: loading ? null : onSignIn,
                  child: loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Sign In',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                ),
              ),
              const SizedBox(height: 15),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 12, color: Color(0xFF94A3B8)),
                  SizedBox(width: 5),
                  Text('Enterprise encryption',
                      style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 10)),
                ],
              ),
            ],
          ),
        ),
      );

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFD1D5DB), fontSize: 11),
        prefixIcon: Icon(icon, size: 18, color: const Color(0xFFE2E8F0)),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white.withValues(alpha: .08),
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white24)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.white24)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF60A5FA), width: 1.4)),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      );
}

class _FeatureStrip extends StatelessWidget {
  const _FeatureStrip();

  @override
  Widget build(BuildContext context) => const Row(
        children: [
          Expanded(
              child:
                  _Feature(icon: Icons.bolt_outlined, title: 'Lightning Fast')),
          SizedBox(width: 10),
          Expanded(
              child:
                  _Feature(icon: Icons.shield_outlined, title: 'Ultra Secure')),
          SizedBox(width: 10),
          Expanded(
              child: _Feature(
                  icon: Icons.auto_awesome_outlined, title: 'AI Powered')),
        ],
      );
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .07),
          border: Border.all(color: Colors.white.withValues(alpha: .22)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFFA78BFA), size: 19),
            const SizedBox(height: 5),
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
