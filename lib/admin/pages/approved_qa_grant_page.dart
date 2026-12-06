import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/state/approved_qa_grant_operation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// No sidebar entry, target field, query parameter, retry or revoke control.
class ApprovedQaGrantPage extends StatefulWidget {
  const ApprovedQaGrantPage({super.key});

  @override
  State<ApprovedQaGrantPage> createState() => _ApprovedQaGrantPageState();
}

class _ApprovedQaGrantPageState extends State<ApprovedQaGrantPage> {
  ApprovedQaGrantOperation? _operation;
  bool _confirmed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _operation ??=
        ApprovedQaGrantOperation.forLocalBuild(context.read<AdminAuthStore>());
  }

  @override
  void dispose() {
    _operation?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AdminAuthStore>();
    final op = _operation!;
    return AnimatedBuilder(
      animation: op,
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Approved QA grant',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            const Text('Family · expires 13 December 2026 at 19:00 UTC'),
            const Text(ApprovedQaGrantOperation.ticket),
            const Text(ApprovedQaGrantOperation.reason),
            const SizedBox(height: 16),
            const Text(
                'One local browser and one operator only. This page does '
                'not establish identity, server authorization or grant state.'),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              onChanged: op.phase == QaGrantPhase.ready
                  ? (value) => setState(() => _confirmed = value == true)
                  : null,
              title: const Text('Root has just reconfirmed the privately bound '
                  'QA owner, zero unrevoked grants and no competing writer.'),
            ),
            FilledButton(
              onPressed: op.canSubmit && _confirmed
                  ? () => op.submit(rootPreflightConfirmed: _confirmed)
                  : null,
              child: const Text('Submit approved grant once'),
            ),
            const SizedBox(height: 16),
            Text(switch (op.phase) {
              QaGrantPhase.ready => 'Awaiting the approved local preflight and '
                  'existing owner/billing AAL2 session.',
              QaGrantPhase.checking => 'Checking the one-use intent marker…',
              QaGrantPhase.sending => 'One request pending. Do not retry.',
              QaGrantPhase.observed => 'Matching RPC result observed. Root must '
                  'reconcile the grant and audit read-only; no retry or revoke here.',
              QaGrantPhase.blocked => 'No dispatch from this attempt. Root must '
                  'reconcile the intent marker and current grant before any further action.',
              QaGrantPhase.uncertain =>
                'Outcome uncertain. Preserve this attempt; '
                    'root must reconcile the grant and audit read-only. Do not retry.',
            }),
          ],
        ),
      ),
    );
  }
}
