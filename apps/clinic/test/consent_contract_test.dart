import 'dart:convert';
import 'dart:io';

import 'package:dantara_clinic/data/consent_texts.dart';
import 'package:flutter_test/flutter_test.dart';

/// The patient-link edge function shows its own copy of the consent wording
/// (supabase/functions/_shared/consent.ts). Both must hash the same.
void main() {
  test('consent wording matches the edge functions', () {
    final hashes = (jsonDecode(File('../../supabase/functions/_shared/fixtures/consent_hashes.json').readAsStringSync()) as Map)
        .cast<String, String>();
    for (final entry in hashes.entries) {
      final [purpose, version] = entry.key.split('/');
      expect(ConsentTexts.sha256Of(purpose, version), entry.value, reason: entry.key);
    }
  });
}
