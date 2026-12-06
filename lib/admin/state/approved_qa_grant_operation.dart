import 'dart:async';

import 'package:curavault_admin/admin/auth/admin_auth_store.dart';
import 'package:curavault_admin/admin/auth/admin_rbac.dart';
import 'package:curavault_admin/admin/data/supabase/supabase_client.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum QaGrantPhase { ready, checking, sending, observed, blocked, uncertain }

/// Single local operator attempt, not server authorization or idempotency.
/// Root must control one browser/writer and reconcile any attempted operation.
class ApprovedQaGrantOperation extends ChangeNotifier {
  ApprovedQaGrantOperation({
    required AdminAuthStore auth,
    required String target,
    required Future<bool> Function() reserveAttempt,
    required bool Function() currentSdkAal2,
    required Future<Object?> Function(Map<String, dynamic>) invoke,
    required bool localBuild,
  })  : _auth = auth,
        _target = target,
        _reserveAttempt = reserveAttempt,
        _currentSdkAal2 = currentSdkAal2,
        _invoke = invoke,
        _localBuild = localBuild;

  static const ticket = 'CV-LIVE-FUNCTIONAL-ADMISSION-20261206-01';
  static const reason = 'Owner-approved synthetic functional testing';
  static const expiry = '2026-12-13T19:00:00Z';
  static const plan = 'family';
  static const rpc = 'admin_grant_complimentary_plan';
  static const marker = 'control.$ticket.attempted';
  static const targetDefine = String.fromEnvironment('CV_QA_GRANT_TARGET_UUID');
  static const enabled = bool.fromEnvironment('CV_LOCAL_APPROVED_QA_GRANT');

  static bool get localBuildAllowed =>
      enabled &&
      kIsWeb &&
      kDebugMode &&
      Uri.base.scheme == 'http' &&
      const {'localhost', '127.0.0.1', '::1'}.contains(Uri.base.host);

  static ApprovedQaGrantOperation forLocalBuild(AdminAuthStore auth) {
    final client = ControlSupabaseClient.tryGet();
    return ApprovedQaGrantOperation(
      auth: auth,
      target: targetDefine,
      localBuild: localBuildAllowed,
      reserveAttempt: reserveLocalAttempt,
      currentSdkAal2: () =>
          client != null &&
          client.auth.currentUser?.id == auth.authUid &&
          client.auth.currentSession != null &&
          !client.auth.currentSession!.isExpired &&
          client.auth.mfa.getAuthenticatorAssuranceLevel().currentLevel ==
              AuthenticatorAssuranceLevels.aal2,
      invoke: (params) async {
        if (client == null) throw StateError('client_unavailable');
        return client.rpc(rpc, params: params);
      },
    );
  }

  @visibleForTesting
  static Future<bool> reserveLocalAttempt() async {
    // Constant public ticket + boolean ONLY. Never persist target or actor.
    // Not atomic across tabs; one root-controlled writer is mandatory.
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.containsKey(marker)) return false;
    if (!await prefs.setBool(marker, true)) return false;
    await prefs.reload();
    return prefs.getBool(marker) == true;
  }

  final AdminAuthStore _auth;
  final String _target;
  final bool _localBuild;
  final Future<bool> Function() _reserveAttempt;
  final bool Function() _currentSdkAal2;
  final Future<Object?> Function(Map<String, dynamic>) _invoke;
  QaGrantPhase _phase = QaGrantPhase.ready;
  bool _disposed = false;
  QaGrantPhase get phase => _phase;

  static bool _uuid(Object? value) =>
      value is String &&
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
          .hasMatch(value);

  bool get _authorized {
    final role = _auth.role;
    return _auth.isAuthorized &&
        _auth.hasAal2 &&
        _auth.authUid != null &&
        role != null &&
        AdminRbac.canPerformBillingAction(
            role, BillingAdminAction.grantManualCompAccess);
  }

  bool get canSubmit =>
      !_disposed &&
      _phase == QaGrantPhase.ready &&
      _localBuild &&
      _uuid(_target) &&
      _authorized;

  void _set(QaGrantPhase next) {
    _phase = next;
    if (!_disposed) notifyListeners();
  }

  Future<void> submit({required bool rootPreflightConfirmed}) async {
    if (!canSubmit || !rootPreflightConfirmed) return;
    final actor = _auth.authUid;
    _set(QaGrantPhase.checking); // Synchronous fence before the first await.
    try {
      if (!_currentSdkAal2()) {
        _set(QaGrantPhase.blocked);
        return;
      }
      if (!await _reserveAttempt()) {
        _set(QaGrantPhase.blocked);
        return;
      }
      if (_disposed ||
          !_authorized ||
          _auth.authUid != actor ||
          !_currentSdkAal2()) {
        _set(QaGrantPhase.blocked);
        return;
      }
      _set(QaGrantPhase.sending);
      final result = await _invoke({
        'p_target_user_id': _target,
        'p_plan_key': plan,
        'p_expires_at': expiry,
        'p_reason': reason,
        'p_ticket_reference': ticket,
      }).timeout(const Duration(seconds: 20));
      if (_disposed ||
          !_authorized ||
          _auth.authUid != actor ||
          !_currentSdkAal2() ||
          !_matches(result)) {
        _set(QaGrantPhase.uncertain);
        return;
      }
      _set(QaGrantPhase.observed);
    } catch (_) {
      // No raw exceptions, identity, request, response or token in logs/UI.
      // Marker may already exist; never clear it or retry automatically.
      _set(QaGrantPhase.uncertain);
    }
  }

  bool _matches(Object? result) {
    if (result is! List || result.length != 1 || result.single is! Map) {
      return false;
    }
    final row = result.single as Map;
    final until = row['expires_at'];
    return _uuid(row['grant_id']) &&
        row['target_user_id'] == _target &&
        row['grant_plan'] == plan &&
        row['effective_plan'] == plan &&
        until is String &&
        DateTime.tryParse(until)?.toUtc() == DateTime.parse(expiry);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
