import 'package:meta/meta.dart';

/// Languages a patient can be written to in, by the code stored in
/// `patients.preferred_language`. Each name is written in its own script.
const patientLanguages = {'en': 'English', 'te': 'తెలుగు', 'hi': 'हिंदी'};

/// [code] when it is one we know, otherwise English.
String patientLanguageOr(String? code) => patientLanguages.containsKey(code) ? code! : 'en';

/// Whether [text] has letters of an Indian script. Bills and other PDFs are in
/// English and cannot print them.
bool hasIndianScript(String text) => text.runes.any((r) => r >= 0x0900 && r <= 0x0DFF);

/// A procedure's name and after-care in another language.
@immutable
class ProcedureTranslation {
  const ProcedureTranslation({this.name = '', this.aftercare = '', this.checked = false});

  factory ProcedureTranslation.fromJson(Map<String, Object?> j) => ProcedureTranslation(
        name: j['name'] as String? ?? '',
        aftercare: j['aftercare'] as String? ?? '',
        checked: j['checked'] as bool? ?? false,
      );

  final String name;

  /// One instruction per line, like [Procedure.aftercare].
  final String aftercare;

  /// Someone at the clinic has read it: patients never see wording until then.
  final bool checked;

  bool get isEmpty => name.trim().isEmpty && aftercare.trim().isEmpty;

  Map<String, Object?> toJson() => {'name': name.trim(), 'aftercare': aftercare.trim(), 'checked': checked};
}
