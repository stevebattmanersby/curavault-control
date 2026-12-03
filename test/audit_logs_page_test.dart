import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/pages/audit_logs_page.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('a failed refresh hides cached events and disables CSV export',
      (tester) async {
    final store = _AuditStore();
    final auth = _SyntheticAuth(AdminRole.owner);
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(store.dispose);
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminStore>.value(value: store),
          ChangeNotifierProvider<AdminAuthStore>.value(value: auth),
        ],
        child: const MaterialApp(home: Scaffold(body: AuditLogsPage())),
      ),
    );

    expect(find.text('Date filtering is unavailable for live events.'),
        findsOneWidget);
    await tester.tap(find.text('admin_login'));
    await tester.pumpAndSettle();
    expect(find.text('Event ID: synthetic-event'), findsOneWidget);

    expect(find.textContaining('CSV exports cover those rows only.'),
        findsOneWidget);
    final export = find.widgetWithText(TextButton, 'Export CSV');
    expect(tester.widget<TextButton>(export).onPressed, isNotNull);

    store.changeFiltersWithoutLoading();
    await tester.pumpAndSettle();
    expect(find.text('admin_login'), findsNothing);
    expect(
        find.text('Refresh to load events for these filters.'), findsOneWidget);
    expect(tester.widget<TextButton>(export).onPressed, isNull);

    store.failRefresh();
    await tester.pumpAndSettle();

    expect(find.text('admin_login'), findsNothing);
    expect(find.text('Audit events are unavailable.'), findsOneWidget);
    expect(tester.widget<TextButton>(export).onPressed, isNull);
  });
  testWidgets('only owner and compliance can export loaded rows',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _SyntheticAuth(null);
    final store = _AuditStore();
    addTearDown(auth.dispose);
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminStore>.value(value: store),
          ChangeNotifierProvider<AdminAuthStore>.value(value: auth),
        ],
        child: const MaterialApp(home: Scaffold(body: AuditLogsPage())),
      ),
    );

    final export = find.widgetWithText(TextButton, 'Export CSV');
    expect(export, findsNothing);
    for (final role in [
      AdminRole.owner,
      AdminRole.admin,
      AdminRole.support,
      AdminRole.compliance,
      AdminRole.billing,
      AdminRole.readOnly,
    ]) {
      auth.setRole(role);
      await tester.pumpAndSettle();
      if (role == AdminRole.owner || role == AdminRole.compliance) {
        expect(tester.widget<TextButton>(export).onPressed, isNotNull);
      } else {
        expect(export, findsNothing, reason: role.name);
      }
    }

    auth.setRole(null);
    await tester.pumpAndSettle();
    expect(export, findsNothing);
  });

  testWidgets('short viewport can scroll from filters to audit events',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _SyntheticAuth(AdminRole.compliance);
    final store = _AuditStore();
    addTearDown(auth.dispose);
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminStore>.value(value: store),
          ChangeNotifierProvider<AdminAuthStore>.value(value: auth),
        ],
        child: const MaterialApp(home: Scaffold(body: AuditLogsPage())),
      ),
    );
    expect(tester.takeException(), isNull);
    final event = find.text('admin_login');
    await tester.ensureVisible(event);
    await tester.pumpAndSettle();
    expect(event.hitTestable(), findsOneWidget);
    await tester.tap(event);
    await tester.pumpAndSettle();
    expect(find.text('Event ID: synthetic-event'), findsOneWidget);
  });
}

class _SyntheticAuth extends ChangeNotifier implements AdminAuthStore {
  _SyntheticAuth(this.role);

  void setRole(AdminRole? next) {
    role = next;
    notifyListeners();
  }

  @override
  AdminRole? role;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AuditStore extends ChangeNotifier implements AdminStore {
  AdminDataSourceKind _kind = AdminDataSourceKind.live;
  bool _matchesQuery = true;

  @override
  bool get auditLogsMatchQuery => _matchesQuery;

  @override
  AdminUser? get currentAdmin => null;
  @override
  AuditLogQuery get auditLogQuery => const AuditLogQuery();
  @override
  AuditSummarySnapshot? get auditSummary => null;
  @override
  bool get isAuditLogsLoading => false;
  @override
  List<AuditLogEntry> get auditLogs => [
        AuditLogEntry(
          id: 'synthetic-event',
          adminUserId: 'synthetic-owner',
          actionType: 'admin_login',
          result: 'success',
          createdAt: DateTime.utc(2026, 12, 2),
        ),
      ];

  @override
  AdminDataSourceStatus dataSource(AdminDataSourceKey key) =>
      AdminDataSourceStatus(kind: _kind);

  void failRefresh() {
    _kind = AdminDataSourceKind.error;
    notifyListeners();
  }

  void changeFiltersWithoutLoading() {
    _matchesQuery = false;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
