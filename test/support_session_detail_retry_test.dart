import 'dart:async';
import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/pages/support_session_detail_page.dart';
import 'package:curavault_admin/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _SupportStore extends ChangeNotifier implements AdminStore {
  final sessionIds = <String>[];
  final retry = Completer<SupportSessionDetail?>();

  @override
  AdminUser? get currentAdmin => null;

  @override
  Future<SupportSessionDetail?> getSupportSessionDetail(String id) async {
    sessionIds.add(id);
    if (sessionIds.length == 1) throw StateError('synthetic unavailable');
    return retry.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('retry uses the same session and disables repeat during loading',
      (tester) async {
    final store = _SupportStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AdminStore>.value(
      value: store,
      child: const MaterialApp(
        home: Scaffold(
            body: SupportSessionDetailPage(supportSessionId: 'case-a')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Session details unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry session'));
    await tester.pump();
    expect(store.sessionIds, ['case-a', 'case-a']);
    expect(find.text('Retry session'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    store.retry.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Retry session'), findsOneWidget);
  });
}
