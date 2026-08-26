import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthProvider();
  runApp(ChangeNotifierProvider.value(value: auth, child: const AthensApp()));
  await auth.initialize();
}
