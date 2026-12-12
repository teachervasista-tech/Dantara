import 'package:meta/meta.dart';

/// What happened. [view], [print], [save] and [export] are uses of a record,
/// not changes: opening a file, opening the print window, saving a copy to a
/// device, copying a report out of the app.
enum AuditAction { insert, update, delete, view, print, save, export }

/// One row of the append-only audit log.
@immutable
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.at,
    required this.action,
    required this.tableName,
    this.rowId,
    this.patientId,
    this.patientName,
    this.actorName,
    this.changed = const {},
    this.row,
  });

  final String id;
  final DateTime at;
  final AuditAction action;
  final String tableName;
  final String? rowId;
  final String? patientId;
  final String? patientName;

  /// Staff member's name; null for the system (webhooks, scheduled jobs).
  final String? actorName;

  /// For updates: column → (old, new).
  final Map<String, (Object?, Object?)> changed;

  /// For inserts and deletes: the whole row.
  final Map<String, Object?>? row;

  /// "Payment recorded", "Appointment changed: status booked → confirmed"…
  String get summary {
    // A payment printed or saved is its receipt.
    final thing = tableName == 'payments' && (action == AuditAction.print || action == AuditAction.save)
        ? 'Receipt'
        : auditTableLabels[tableName] ?? tableName.replaceAll('_', ' ');
    return switch (action) {
      AuditAction.view => tableName == 'patients' ? 'Opened $thing record' : '$thing opened',
      AuditAction.print => '$thing printed',
      AuditAction.save => '$thing saved as a copy',
      AuditAction.export => '$thing exported',
      AuditAction.insert => '$thing added',
      AuditAction.delete => '$thing deleted',
      AuditAction.update => changed.isEmpty
          ? '$thing changed'
          : '$thing changed: ${changed.entries.where((e) => !_noise.contains(e.key)).map((e) => '${e.key.replaceAll('_', ' ')} ${_show(e.value.$1)} → ${_show(e.value.$2)}').join('; ')}',
    };
  }

  /// Text to match against a search box.
  String get searchText => [summary, actorName, patientName, tableName].whereType<String>().join(' ').toLowerCase();
}

const _noise = {'updated_at'};

String _show(Object? v) {
  if (v == null) return '—';
  final s = v.toString();
  return s.length > 40 ? '${s.substring(0, 37)}…' : s;
}

/// Readable names for audited tables.
const auditTableLabels = {
  'patients': 'Patient',
  'medical_alerts': 'Medical alert',
  'consents': 'Consent',
  'appointments': 'Appointment',
  'encounters': 'Visit note',
  'tooth_findings': 'Chart finding',
  'prescriptions': 'Prescription',
  'attachments': 'File',
  'treatment_plans': 'Treatment plan',
  'plan_items': 'Plan item',
  'plan_acceptances': 'Plan decision',
  'invoices': 'Invoice',
  'payments': 'Payment',
  'refunds': 'Refund',
  'credit_notes': 'Credit note',
  'cash_up_sessions': 'Cash-up',
  'staff_members': 'Staff member',
  'procedures': 'Procedure',
  'branches': 'Clinic settings',
  'organizations': 'Clinic',
  'message_templates': 'Message wording',
  'patient_requests': 'Patient request',
  'clinic_accounts': 'Account keys',
  'reports': 'Report',
};
