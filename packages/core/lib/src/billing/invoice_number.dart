/// Indian financial year (April–March) containing [date], e.g. 2026-27.
({int startYear, String label, String shortLabel}) financialYear(DateTime date) {
  final start = date.month >= 4 ? date.year : date.year - 1;
  final endShort = ((start + 1) % 100).toString().padLeft(2, '0');
  final startShort = (start % 100).toString().padLeft(2, '0');
  return (startYear: start, label: '$start-$endShort', shortLabel: '$startShort-$endShort');
}

final _allowed = RegExp(r'^[A-Za-z0-9/\-]+$');

/// Builds a GST-compliant invoice number: at most 16 characters, unique within a
/// financial year, using only letters, digits, '/' and '-'.
///
/// Example: `invoiceNumber(prefix: 'KRM', date: 2026-12-08, sequence: 42)` → `KRM/26-27/00042`.
String invoiceNumber({required String prefix, required DateTime date, required int sequence, int pad = 5}) {
  if (sequence < 1) throw ArgumentError.value(sequence, 'sequence', 'must be >= 1');
  final fy = financialYear(date).shortLabel;
  final number = '$prefix/$fy/${sequence.toString().padLeft(pad, '0')}';
  if (!_allowed.hasMatch(number)) {
    throw ArgumentError('Invoice number "$number" has characters GST does not allow');
  }
  if (number.length > 16) {
    throw ArgumentError('Invoice number "$number" is longer than 16 characters; use a shorter prefix');
  }
  return number;
}
