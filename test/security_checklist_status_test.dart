import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/data/mock_admin_repository.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/pages/security_checklist_page.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('failed refresh hides stale security signals and explains why', (
    tester,
  ) async {
    final auth = AdminAuthStore();
    final repository = _SecurityRepository();
    final store = AdminStore(auth: auth, repository: repository);
    addTearDown(auth.dispose);
    addTearDown(store.dispose);
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminStore>.value(value: store),
          ChangeNotifierProvider<AdminAuthStore>.value(value: auth),
        ],
        child: const MaterialApp(home: SecurityChecklistPage()),
      ),
    );

    await store.refreshSecurityChecklist();
    await tester.pumpAndSettle();
    expect(find.text('Audit logging enabled'), findsOneWidget);

    repository.failure = StateError('Private request details');
    await store.refreshSecurityChecklist();
    await tester.pumpAndSettle();
    expect(find.text('Audit logging enabled'), findsNothing);
    expect(find.textContaining('Private request details'), findsNothing);
    expect(
      find.text('Security signals could not be refreshed.'),
      findsOneWidget,
    );

    repository.failure = AdminNotInstrumentedException();
    await store.refreshSecurityChecklist();
    await tester.pumpAndSettle();
    expect(find.text('Audit logging enabled'), findsNothing);
    expect(
      find.text('Security monitoring is not instrumented.'),
      findsOneWidget,
    );
    expect(find.text('Security signals could not be refreshed.'), findsNothing);

    repository.failure = null;
    await store.refreshSecurityChecklist();
    await tester.pumpAndSettle();
    expect(find.text('Audit logging enabled'), findsOneWidget);
    expect(find.text('Security monitoring is not instrumented.'), findsNothing);
  });
}

class _SecurityRepository extends MockAdminRepository {
  Object? failure;

  @override
  Future<SecurityChecklistSnapshot> getSecurityChecklistSnapshot() async {
    final currentFailure = failure;
    if (currentFailure != null) throw currentFailure;
    return const SecurityChecklistSnapshot(
      rlsEnabled: null,
      adminAuthEnabled: true,
      auditLoggingEnabled: true,
      noServiceRoleKeyDetected: true,
      noRawHealthTableAccessDetected: true,
      lastAdminLoginAt: null,
      lastAuditEventAt: null,
      activeSupportSessions: 0,
      expiredSupportSessions: 0,
    );
  }
}
