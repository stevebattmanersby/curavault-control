import 'package:go_router/go_router.dart';
import 'package:curavault_admin/admin/pages/support_session_detail_page.dart';
import 'package:curavault_admin/admin/data/data_source_status.dart';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/pages/support_queue_page.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('recent queue searches exact fetched references only',
      (tester) async {
    final store = _QueueStore(AdminDataSourceKind.live);
    await _pumpQueue(tester, store);
    expect(find.text('Showing 2 of 2 fetched sessions.'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.textContaining('approved internal incident channel'),
        findsOneWidget);
    expect(find.text('on_file'), findsNothing);
    expect(find.text('unrelated-private-field'), findsNothing);
    expect(
        find.text('Case creation and lifecycle changes', skipOffstage: false),
        findsNothing);
    expect(find.textContaining('Case creation and lifecycle changes'),
        findsOneWidget);

    await tester.enterText(find.byType(TextField), ' SUP-9021 ');
    await tester.pump();
    expect(find.text('Showing 1 of 2 fetched sessions.'), findsOneWidget);
    expect(find.text('SUP-9022'), findsNothing);

    await tester.enterText(find.byType(TextField), 'SUP-902');
    await tester.pump();
    expect(find.text('No matching sessions in the fetched window.'),
        findsOneWidget);
    expect(store.refreshes, 0);
    await tester.tap(find.text('Refresh queue'));
    await tester.pumpAndSettle();
    expect(store.refreshes, 1);
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'SUP-902');
    expect(find.text('No matching sessions in the fetched window.'),
        findsOneWidget);
  });

  testWidgets('returning from a session keeps the selected queue filter',
      (tester) async {
    final store = _QueueStore(AdminDataSourceKind.live);
    final router = GoRouter(
      initialLocation: '/support',
      routes: [
        GoRoute(
          path: '/support',
          builder: (_, __) => const Scaffold(body: SupportQueuePage()),
          routes: [
            GoRoute(
              path: ':sessionId',
              builder: (_, state) => Scaffold(
                body: SupportSessionDetailPage(
                  supportSessionId: state.pathParameters['sessionId']!,
                ),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(store.dispose);
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ChangeNotifierProvider<AdminStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SUP-9021');
    await tester.pump();
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.text('Session details unavailable'), findsOneWidget);
    await tester.tap(find.text('Back to support queue'));
    await tester.pumpAndSettle();
    expect(find.text('SUP-9021'), findsWidgets);
    expect(find.text('Showing 1 of 2 fetched sessions.'), findsOneWidget);
  });

  testWidgets('failed retrieval hides previously fetched sessions',
      (tester) async {
    await _pumpQueue(tester, _QueueStore(AdminDataSourceKind.error));
    expect(find.text('Unable to load the support queue.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('SUP-9021'), findsNothing);
  });
}

Future<void> _pumpQueue(WidgetTester tester, _QueueStore store) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AdminStore>.value(
      value: store,
      child: const MaterialApp(home: Scaffold(body: SupportQueuePage())),
    ),
  );
}

class _QueueStore extends ChangeNotifier implements AdminStore {
  _QueueStore(this.kind);
  final AdminDataSourceKind kind;
  int refreshes = 0;

  @override
  Future<SupportSessionDetail?> getSupportSessionDetail(String id) async =>
      null;

  @override
  AdminUser? get currentAdmin => null;

  @override
  AdminDataSourceStatus dataSource(AdminDataSourceKey key) =>
      AdminDataSourceStatus(kind: kind, lastRefreshedAt: DateTime.utc(2026));

  @override
  List<SupportSessionSummary> get supportSessions => [
        for (final reference in ['SUP-9021', 'SUP-9022'])
          SupportSessionSummary(
            supportSessionId: 'session-$reference',
            userId: 'unrelated-private-field',
            ticketReference: reference,
            consentStatus: 'on_file',
            status: reference == 'SUP-9021'
                ? SupportSessionStatus.active
                : SupportSessionStatus.closed,
            assignedAdmin: null,
            createdAt: DateTime.utc(2026),
            accessExpiresAt: null,
            updatedAt: DateTime.utc(2026),
          ),
      ];

  @override
  Future<void> refreshSupportQueue() async {
    refreshes++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
