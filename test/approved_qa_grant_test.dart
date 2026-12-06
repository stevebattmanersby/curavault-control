import 'dart:async';
import 'dart:io';

import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/state/approved_qa_grant_operation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Non-personal test UUIDs only. No actual operator or selected owner is stored.
const target = '11111111-1111-4111-8111-111111111111';
const actor = '22222222-2222-4222-8222-222222222222';
const grant = '33333333-3333-4333-8333-333333333333';

class FixtureAuth extends AdminAuthStore {
  AdminRole? fixtureRole = AdminRole.owner;
  bool authorized = true;
  bool aal2 = true;
  String? uid = actor;
  @override
  AdminRole? get role => fixtureRole;
  @override
  bool get isAuthorized => authorized;
  @override
  bool get hasAal2 => aal2;
  @override
  String? get authUid => uid;
}

Object validResult() => [
      {
        'grant_id': grant,
        'target_user_id': target,
        'grant_plan': 'family',
        'effective_plan': 'family',
        'expires_at': '2026-12-13T19:00:00+00:00',
        'billing_plan': 'starter',
      }
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FixtureAuth auth;
  late List<String> order;
  late List<Map<String, dynamic>> calls;
  late Future<bool> Function() reserve;
  late bool sdkAal2;
  late Future<Object?> Function(Map<String, dynamic>) invoke;

  ApprovedQaGrantOperation operation(
      {String boundTarget = target, bool local = true}) {
    final op = ApprovedQaGrantOperation(
      auth: auth,
      target: boundTarget,
      localBuild: local,
      reserveAttempt: () => reserve(),
      currentSdkAal2: () => sdkAal2,
      invoke: (params) => invoke(params),
    );
    addTearDown(op.dispose);
    return op;
  }

  setUp(() {
    auth = FixtureAuth();
    addTearDown(auth.dispose);
    order = [];
    calls = [];
    sdkAal2 = true;
    reserve = () async {
      order.add('verified-intent');
      return true;
    };
    invoke = (params) async {
      order.add('rpc');
      calls.add(params);
      return validResult();
    };
  });

  test('fixed exact approved inputs dispatch only after verified intent',
      () async {
    final op = operation();
    await op.submit(rootPreflightConfirmed: true);
    expect(order, ['verified-intent', 'rpc']);
    expect(calls.single, {
      'p_target_user_id': target,
      'p_plan_key': 'family',
      'p_expires_at': '2026-12-13T19:00:00Z',
      'p_reason': 'Owner-approved synthetic functional testing',
      'p_ticket_reference': 'CV-LIVE-FUNCTIONAL-ADMISSION-20261206-01',
    });
    expect(op.phase, QaGrantPhase.observed);
    await op.submit(rootPreflightConfirmed: true);
    expect(calls, hasLength(1));
  });

  test('AAL1, inactive, unknown and nonbilling roles never dispatch', () async {
    for (final role
        in AdminRole.values.where((r) => !AdminRbac.billing.contains(r))) {
      auth.fixtureRole = role;
      await operation().submit(rootPreflightConfirmed: true);
    }
    auth.fixtureRole = null;
    await operation().submit(rootPreflightConfirmed: true);
    auth.fixtureRole = AdminRole.owner;
    auth.aal2 = false;
    await operation().submit(rootPreflightConfirmed: true);
    auth.aal2 = true;
    auth.authorized = false;
    await operation().submit(rootPreflightConfirmed: true);
    expect(order, isEmpty);
    expect(calls, isEmpty);
  });

  test('billing reuses existing RBAC; absent local binding/preflight refuses',
      () async {
    auth.fixtureRole = AdminRole.billing;
    await operation(local: false).submit(rootPreflightConfirmed: true);
    await operation(boundTarget: '').submit(rootPreflightConfirmed: true);
    await operation().submit(rootPreflightConfirmed: false);
    expect(calls, isEmpty);
    await operation().submit(rootPreflightConfirmed: true);
    expect(calls, hasLength(1));
  });

  test('SDK AAL1 and failed or unsupported intent marker block send', () async {
    sdkAal2 = false;
    await operation().submit(rootPreflightConfirmed: true);
    expect(order, isEmpty);
    sdkAal2 = true;
    reserve = () async => false;
    final blocked = operation();
    await blocked.submit(rootPreflightConfirmed: true);
    expect(blocked.phase, QaGrantPhase.blocked);
    reserve = () async => throw UnsupportedError('synthetic');
    final uncertain = operation();
    await uncertain.submit(rootPreflightConfirmed: true);
    expect(uncertain.phase, QaGrantPhase.uncertain);
    expect(calls, isEmpty);
  });

  test('double click during intent reservation cannot issue a second RPC',
      () async {
    final pending = Completer<bool>();
    reserve = () => pending.future;
    final op = operation();
    final first = op.submit(rootPreflightConfirmed: true);
    await op.submit(rootPreflightConfirmed: true);
    pending.complete(true);
    await first;
    expect(calls, hasLength(1));
  });

  test('actor or AAL change while intent is pending blocks RPC', () async {
    final pending = Completer<bool>();
    reserve = () => pending.future;
    final op = operation();
    final future = op.submit(rootPreflightConfirmed: true);
    auth.uid = null;
    pending.complete(true);
    await future;
    expect(calls, isEmpty);
    expect(op.phase, QaGrantPhase.blocked);
  });

  test('SDK AAL2 loss while RPC is pending leaves completion uncertain',
      () async {
    final pending = Completer<Object?>();
    invoke = (params) {
      calls.add(params);
      return pending.future;
    };
    final op = operation();
    final future = op.submit(rootPreflightConfirmed: true);
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(1));
    sdkAal2 = false;
    pending.complete(validResult());
    await future;
    expect(op.phase, QaGrantPhase.uncertain);
    await op.submit(rootPreflightConfirmed: true);
    expect(calls, hasLength(1));
  });

  test('ambiguous, multiple or mismatched response remains terminal', () async {
    for (final result in [
      null,
      [],
      [validResult(), validResult()],
      [
        {'grant_id': grant}
      ],
      [
        {
          'grant_id': grant,
          'target_user_id': target,
          'grant_plan': 'plus',
          'effective_plan': 'family',
          'expires_at': ApprovedQaGrantOperation.expiry
        }
      ]
    ]) {
      invoke = (params) async {
        calls.add(params);
        return result;
      };
      final op = operation();
      await op.submit(rootPreflightConfirmed: true);
      expect(op.phase, QaGrantPhase.uncertain);
      final count = calls.length;
      await op.submit(rootPreflightConfirmed: true);
      expect(calls.length, count);
    }
  });

  testWidgets('timed out dispatch stays uncertain after late completion',
      (tester) async {
    final pending = Completer<Object?>();
    invoke = (params) {
      calls.add(params);
      return pending.future;
    };
    final op = operation();
    final future = op.submit(rootPreflightConfirmed: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    await future;
    expect(op.phase, QaGrantPhase.uncertain);
    pending.complete(validResult());
    await tester.pump();
    await op.submit(rootPreflightConfirmed: true);
    expect(op.phase, QaGrantPhase.uncertain);
    expect(calls, hasLength(1));
  });

  test(
      'only public ticket marker persists and survives reconstructed operation',
      () async {
    SharedPreferences.setMockInitialValues({});
    expect(await ApprovedQaGrantOperation.reserveLocalAttempt(), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {ApprovedQaGrantOperation.marker});
    expect(prefs.getBool(ApprovedQaGrantOperation.marker), isTrue);
    expect(await ApprovedQaGrantOperation.reserveLocalAttempt(), isFalse);
    for (final malformed in [false, 'attempted', 1]) {
      SharedPreferences.setMockInitialValues(
          {ApprovedQaGrantOperation.marker: malformed});
      expect(await ApprovedQaGrantOperation.reserveLocalAttempt(), isFalse);
    }
  });

  test('source has closed local route and no retry, revoke or generic action',
      () {
    final op = File('lib/admin/state/approved_qa_grant_operation.dart')
        .readAsStringSync();
    final nav = File('lib/nav.dart').readAsStringSync();
    expect(nav, contains('if (ApprovedQaGrantOperation.localBuildAllowed)'));
    expect(op, contains('kDebugMode'));
    expect(op, contains('kIsWeb'));
    expect(op, contains("Uri.base.scheme == 'http'"));
    expect(op, isNot(contains('admin_perform_user_action')));
    expect(op, isNot(contains('admin_revoke_complimentary_plan')));
    expect(op, isNot(contains('debugPrint(')));
    expect(op, isNot(contains('prefs.remove(')));
  });
}
