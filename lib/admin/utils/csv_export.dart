import 'dart:convert';

import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/utils/audit_redactor.dart';

class AdminCsvExport {
  static String auditLogsToCsv(List<AuditLogEntry> logs) {
    final rows = <List<String>>[];
    rows.add([
      'created_at',
      'admin_user_id',
      'target_user_id',
      'action_type',
      'result',
      'reason',
      'ticket_reference',
      'ip_address',
      'user_agent',
      'previous_value_json',
      'new_value_json',
    ]);

    for (final l in logs) {
      rows.add([
        l.createdAt.toIso8601String(),
        l.adminUserId,
        l.targetUserId ?? '',
        l.actionType,
        l.result,
        l.reason ?? '',
        l.ticketReference ?? '',
        l.ipAddress ?? '',
        l.userAgent ?? '',
        AdminAuditRedactor.jsonStringOrNull(l.previousValue),
        AdminAuditRedactor.jsonStringOrNull(l.newValue),
      ]);
    }

    final sb = StringBuffer();
    for (final r in rows) {
      sb.writeln(r.map(_escape).join(','));
    }
    return sb.toString();
  }

  // Apply the spreadsheet text marker before CSV quoting. Preserve the
  // original field after the marker, including its leading whitespace.
  static final _formulaPrefix = RegExp(r'^[=+\-@＝＋－＠]');

  static String _escape(String value) {
    final hasLeadingControl = value.startsWith('\t') ||
        value.startsWith('\r') ||
        value.startsWith('\n');
    final protect =
        hasLeadingControl || _formulaPrefix.hasMatch(value.trimLeft());
    final cell = protect ? "'$value" : value;
    final needsQuotes = protect ||
        cell.contains(',') ||
        cell.contains('"') ||
        cell.contains('\n') ||
        cell.contains('\r');
    if (!needsQuotes) return cell;
    return '"${cell.replaceAll('"', '""')}"';
  }

  static List<int> utf8Bytes(String csv) => const Utf8Encoder().convert(csv);
}
