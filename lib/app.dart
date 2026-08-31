import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/models/domain_models.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/mobile_dashboard.dart';
import 'features/project/project_selection_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/induction_gate_screen.dart';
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
          // Step 1: profile not yet submitted → show onboarding form
          // Step 2: profile submitted, waiting approval → OnboardingScreen shows waiting UI
          final needsOnboarding = !user.profileCompleted ||
              user.approvalStatus == 'waiting_admin_approval' ||
              user.workflowApprovalStatus == 'waiting_admin_approval' ||
              user.userStatus == 'pending_approval';
          if (needsOnboarding) return const OnboardingScreen();
          // Step 3: approved but induction not done → induction gate
          // Same routing rule as the web induction-pending page: once an
          // employee is approved, dashboard access remains locked until the
          // induction is explicitly completed. The API may omit
          // `training_status`, so an approved account is still pending unless
          // it says `completed`.
          final needsInduction =
              (user.approvalStatus == 'approved' &&
                  user.trainingStatus != 'completed') ||
              user.userStatus == 'approved_pending_induction' ||
              user.trainingStatus == 'not_started' ||
              user.trainingStatus == 'pending' ||
              user.accessLevel == 'restricted' ||
              user.accessLevel == 'training_pending' ||
              user.accessLevel == 'pending_password_change';
          if (needsInduction) return const InductionGateScreen();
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
