import 'package:curavault_admin/admin/pages/user_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
