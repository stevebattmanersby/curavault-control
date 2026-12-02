import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/pages/compliance_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _TestAdminAuthStore extends AdminAuthStore {
  _TestAdminAuthStore(this.role, {required this.isAuthorized});

  @override
  final AdminRole? role;

  @override
  final bool isAuthorized;
}

Future<void> _openCompliance(
  WidgetTester tester,
  AdminRole? role, {
  required bool authorized,
}) async {
  final auth = _TestAdminAuthStore(role, isAuthorized: authorized);
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<AdminAuthStore>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: CompliancePage())),
    ),
  );
}

void main() {
  testWidgets('case guidance requires authorized owner or compliance role', (
    tester,
  ) async {
    for (final (role, authorized) in [
      (AdminRole.support, true),
      (AdminRole.owner, false),
      (null, false),
    ]) {
      await _openCompliance(tester, role, authorized: authorized);

      expect(find.text('Compliance access is restricted.'), findsOneWidget);
      expect(find.text('Restricted privacy workflow'), findsNothing);
    }
  });

  testWidgets('authorized roles see unavailable sources without case actions', (
    tester,
  ) async {
    for (final role in [AdminRole.owner, AdminRole.compliance]) {
      await _openCompliance(tester, role, authorized: true);

      expect(find.text('Restricted privacy workflow'), findsOneWidget);
      expect(find.textContaining('policy deadline'), findsOneWidget);
      expect(find.text('Data export requests'), findsOneWidget);
      expect(find.text('Not instrumented'), findsWidgets);
      expect(find.text('0'), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    }
  });
}
