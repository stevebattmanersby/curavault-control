import 'package:curavault_admin/admin/data/models/admin_models.dart';
import 'package:curavault_admin/admin/utils/csv_export.dart';
import 'package:flutter_test/flutter_test.dart';

String exportReason(String reason, {String? ticketReference, String? agent}) =>
    AdminCsvExport.auditLogsToCsv([
      AuditLogEntry(
        id: 'synthetic',
        adminUserId: 'operator',
        actionType: 'review',
        result: 'success',
        reason: reason,
        ticketReference: ticketReference,
        userAgent: agent,
        createdAt: DateTime.utc(2026, 12, 2),
      ),
    ]);

void main() {
  test('marks formula-like cells as literal and retains the original value',
      () {
    for (final value in [
      '=1+2',
      '+42',
      '-42',
      '@note',
      '＝1+2',
      '  =1+2',
      '\u00a0+42',
      '\tplain',
      '\rplain',
      '\nplain',
    ]) {
      expect(exportReason(value), contains(',"\'$value",,,,,'), reason: value);
    }
  });

  test('keeps ordinary whitespace, apostrophes, punctuation and Unicode', () {
    expect(
      exportReason("  O'Connor – review  ", ticketReference: 'case-001'),
      contains(",  O'Connor – review  ,case-001,,,,"),
    );
    expect(exportReason(''), contains(',success,,,,,,'));
  });

  test('quotes delimiters, quotes and line breaks inside a single field', () {
    expect(
      exportReason(
        'note, "=1+2"\nnext line',
        ticketReference: '  =1+2, "tag"',
        agent: 'browser, "test"',
      ),
      contains(
        ',"note, ""=1+2""\nnext line","\'  =1+2, ""tag""",,'
        '"browser, ""test""",,',
      ),
    );
  });
}
