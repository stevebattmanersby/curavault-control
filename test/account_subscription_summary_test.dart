import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/pages/user_detail_page.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('labels reported subscription data and missing fields',
      (tester) async {
    var refreshCount = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AccountSubscriptionSummary(
          plan: 'Plus',
          billingStatus: ' unknown ',
          provider: '—',
          onRefresh: () => refreshCount++,
        ),
      ),
    ));

    expect(find.text('Reported plan'), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
    expect(find.text('Unknown'), findsNWidgets(2));
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.textContaining('Source freshness is unknown'), findsOneWidget);

    await tester.tap(find.byTooltip('Refresh account summary'));
    expect(refreshCount, 1);
  });

  testWidgets('keeps unverified case actions out of account details',
      (tester) async {
    final store = _AccountAdminStore();
    addTearDown(store.dispose);
    for (final role in [
      AdminRole.owner,
      AdminRole.support,
      AdminRole.compliance,
    ]) {
      store.role = role;
      await tester.pumpWidget(
        ChangeNotifierProvider<AdminStore>.value(
          key: ValueKey(role),
          value: store,
          child: const MaterialApp(
            home: Scaffold(body: AccountAdminActions(userId: 'synthetic-user')),
          ),
        ),
      );
      for (final action in [
        AdminUserAction.startSupportSession,
        AdminUserAction.closeSupportSession,
        AdminUserAction.triggerComplianceExport,
        AdminUserAction.triggerDeletionWorkflow,
      ]) {
        expect(find.text(action.label), findsNothing, reason: role.name);
      }
      expect(find.text(AdminUserAction.forceLogout.label),
          role == AdminRole.compliance ? findsNothing : findsOneWidget);
    }
  });
}

class _AccountAdminStore extends ChangeNotifier implements AdminStore {
  AdminRole role = AdminRole.owner;

  @override
  AdminUser get currentAdmin => AdminUser(
        id: 'synthetic-admin',
        email: 'admin@example.invalid',
        role: role,
        isActive: true,
        requireStepUp: true,
        createdAt: DateTime.utc(2026, 12, 2),
        updatedAt: DateTime.utc(2026, 12, 2),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
