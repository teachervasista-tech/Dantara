import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  final at = DateTime(2026, 12, 8, 10);
  AuditEntry entry(AuditAction action, String table, {Map<String, (Object?, Object?)> changed = const {}}) =>
      AuditEntry(id: '1', at: at, action: action, tableName: table, changed: changed, actorName: 'Dr. Kavya Rao', patientName: 'Asha Rao');

  test('audit entries read as plain sentences', () {
    expect(entry(AuditAction.insert, 'payments').summary, 'Payment added');
    expect(entry(AuditAction.view, 'patients').summary, 'Opened Patient record');
    expect(entry(AuditAction.view, 'attachments').summary, 'File opened');
    expect(entry(AuditAction.print, 'payments').summary, 'Receipt printed');
    expect(entry(AuditAction.save, 'payments').summary, 'Receipt saved as a copy');
    expect(entry(AuditAction.save, 'prescriptions').summary, 'Prescription saved as a copy');
    expect(entry(AuditAction.export, 'reports').summary, 'Report exported');
    expect(entry(AuditAction.delete, 'odd_table').summary, 'odd table deleted');
    final e = entry(AuditAction.update, 'appointments',
        changed: const {'status': ('booked', 'confirmed'), 'updated_at': ('a', 'b'), 'cancelled_reason': (null, 'x')});
    expect(e.summary, 'Appointment changed: status booked → confirmed; cancelled reason — → x');
    expect(e.searchText, contains('asha rao'));
    expect(e.searchText, contains('kavya'));
  });
}
