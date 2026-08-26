import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

class ProjectSelectionScreen extends StatelessWidget {
  const ProjectSelectionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Select project'), actions: [
        IconButton(
            tooltip: 'Logout',
            onPressed: auth.busy ? null : auth.logout,
            icon: const Icon(Icons.logout)),
      ]),
      body: SafeArea(
          child: RefreshIndicator(
        onRefresh: auth.initialize,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Welcome, ${auth.user?.name ?? 'User'}',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Choose the project you are working at today.'),
          const SizedBox(height: 20),
          if (auth.error != null) _Message(auth.error!),
          if (auth.projects.isEmpty && !auth.busy)
            const _Message('No projects are assigned to your account.'),
          for (final project in auth.projects)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                  child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: const CircleAvatar(
                    child: Icon(Icons.business_center_outlined)),
                title: Text(project.name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([project.code, project.status]
                    .where((e) => e.isNotEmpty)
                    .join(' • ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: auth.busy ? null : () => auth.selectProject(project),
              )),
            ),
          if (auth.busy)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator())),
        ]),
      )),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text(text, textAlign: TextAlign.center)),
      );
}
