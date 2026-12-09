import 'package:meta/meta.dart';

import '../teeth/fdi.dart';
import '../teeth/findings.dart';

enum AttachmentKind {
  photo('Intraoral photo'),
  iopa('IOPA X-ray'),
  opg('OPG'),
  cbct('CBCT'),
  scan('Intraoral scan'),
  document('Document');

  const AttachmentKind(this.label);
  final String label;
}

@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.patientId,
    required this.kind,
    required this.fileName,
    required this.mimeType,
    required this.createdAt,
    this.teeth = const [],
    this.caption = '',
    this.encounterId,
    this.storagePath,
    this.sizeBytes,
  });
  final String id;
  final String patientId;
  final AttachmentKind kind;
  final String fileName;
  final String mimeType;
  final DateTime createdAt;
  final List<Tooth> teeth;
  final String caption;
  final String? encounterId;
  final String? storagePath;
  final int? sizeBytes;

  bool get isImage => mimeType.startsWith('image/');
}

const maxAttachmentBytes = 25 * 1024 * 1024;

const _allowedMime = {
  'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf',
  'application/dicom', 'application/zip', 'model/stl', 'application/octet-stream',
};

/// MIME type from a file name; DICOM/STL are common for X-rays and scans.
String mimeFromFileName(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'heic' => 'image/heic',
    'pdf' => 'application/pdf',
    'dcm' => 'application/dicom',
    'stl' => 'model/stl',
    'zip' => 'application/zip',
    _ => 'application/octet-stream',
  };
}

/// Why a file cannot be uploaded, or null if it is fine.
String? attachmentProblem({required String fileName, required int sizeBytes}) {
  if (sizeBytes <= 0) return 'The file is empty.';
  if (sizeBytes > maxAttachmentBytes) return 'Files must be under 25 MB.';
  final mime = mimeFromFileName(fileName);
  if (!_allowedMime.contains(mime) || mime == 'application/octet-stream') {
    return 'Use JPG, PNG, WEBP, HEIC, PDF, DICOM, STL or ZIP files.';
  }
  return null;
}

/// Parses "16, 26 36" into teeth; throws [FormatException] naming bad entries.
List<Tooth> parseTeeth(String input) {
  final parts = input.split(RegExp(r'[\s,;]+')).where((s) => s.isNotEmpty);
  final bad = <String>[];
  final teeth = <Tooth>{};
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || !Tooth.isValidFdi(n)) {
      bad.add(p);
    } else {
      teeth.add(Tooth(n));
    }
  }
  if (bad.isNotEmpty) throw FormatException('Not FDI tooth numbers: ${bad.join(', ')}');
  return teeth.toList()..sort();
}

/// What a completed procedure leaves on the chart, by catalogue code.
ToothCondition? conditionForProcedure(String code) => switch (code.toUpperCase()) {
      'CMP' || 'GIC' => ToothCondition.restoration,
      'RCT' || 'PULP' => ToothCondition.rootCanal,
      'ZRC' || 'PFM' => ToothCondition.crown,
      'EXT' || 'SEXT' => ToothCondition.missing,
      'IMP' => ToothCondition.implant,
      _ => null,
    };
