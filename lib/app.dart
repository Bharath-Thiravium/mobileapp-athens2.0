import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/models/domain_models.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/mobile_dashboard.dart';
import 'features/project/project_selection_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'providers/auth_provider.dart';

class AthensApp extends StatefulWidget {
  const AthensApp({super.key});

  @override
  State<AthensApp> createState() => _AthensAppState();
}

class _AthensAppState extends State<AthensApp> {
  bool _darkMode = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Athens Enterprise',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      home: Consumer<AuthProvider>(builder: (context, auth, _) {
        if (auth.status == SessionStatus.loading) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (auth.status == SessionStatus.signedOut) return const LoginScreen();
        if (auth.user?.role == UserRole.projectUser) {
          final user = auth.user!;
          final waitingApproval = user.userStatus == 'pending_approval' ||
              user.approvalStatus == 'waiting_admin_approval' ||
              user.workflowApprovalStatus == 'waiting_admin_approval';
          // The API does not include profile_completed for every existing
          // employee. Only an explicit pending approval status should block
          // the normal dashboard; otherwise established users (such as Pooja)
          // retain the same dashboard access as on the web portal.
          if (waitingApproval) {
            return const OnboardingScreen();
          }
        }
        if (auth.project == null) return const ProjectSelectionScreen();
        return MobileDashboard(
          darkMode: _darkMode,
          onToggleTheme: () => setState(() => _darkMode = !_darkMode),
        );
      }),
    );
  }
}
