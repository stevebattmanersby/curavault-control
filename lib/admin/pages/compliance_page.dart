import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class CompliancePage extends StatelessWidget {
  const CompliancePage({super.key});

  static const _unavailableSources = [
    'Data export requests',
    'Account deletion requests',
    'Consent records',
    'Support access records',
    'Privacy and terms acceptance',
    'Retention monitoring',
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AdminAuthStore>();
    if (!auth.isAuthorized || !AdminRbac.compliance.contains(auth.role)) {
      return const Center(child: Text('Compliance access is restricted.'));
    }

    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Compliance', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        const Card(
          child: ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Restricted privacy workflow'),
            subtitle: Text(
              'Handle requests through the approved restricted privacy process. '
              'Verify the requester’s identity before disclosing information '
              'or changing account state. Keep health information and identity '
              'documents out of routine support records. '
              'In the approved restricted record, note the request reference, '
              'date received, assigned owner, verification status and policy '
              'deadline. Escalate unresolved verification or deadline risk to '
              'the privacy lead.',
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Control data sources', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Control cannot verify these records or counts. Case actions are unavailable here.',
        ),
        const SizedBox(height: 8),
        for (final source in _unavailableSources)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(source),
            subtitle: const Text('Not instrumented'),
          ),
      ],
    );
  }
}
