import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  group('Encounter', () {
    final draft = Encounter(id: 'e1', patientId: 'p1', date: DateTime(2026, 12, 15));

    test('cannot be signed without dentist and complaint/diagnosis', () {
      expect(draft.signingProblems(), hasLength(2));
      expect(() => draft.sign(DateTime(2026, 12, 15, 11)), throwsStateError);
    });

    test('signing locks the note; addenda remain possible', () {
      final signed = draft
          .copyWith(dentistId: 'd1', dentistName: 'Dr. Kavya', chiefComplaint: 'Pain in lower left back tooth')
          .sign(DateTime(2026, 12, 15, 11));
      expect(signed.isSigned, isTrue);
      expect(() => signed.copyWith(notes: 'changed'), throwsStateError);
      expect(() => signed.sign(DateTime(2026, 12, 15, 12)), throwsStateError);
      final withAddendum = signed.copyWith(addenda: [Addendum(text: 'Patient called, pain reduced', at: DateTime(2026, 12, 16))]);
      expect(withAddendum.addenda, hasLength(1));
    });

    test('bad blood pressure blocks signing', () {
      final e = draft.copyWith(dentistId: 'd1', diagnosis: 'Caries', bloodPressure: '80/120');
      expect(e.signingProblems().single, contains('120/80'));
    });
  });

  group('blood pressure', () {
    test('parses and validates', () {
      expect(parseBloodPressure(' 128 / 84 '), (systolic: 128, diastolic: 84));
      expect(parseBloodPressure('abc'), isNull);
      expect(parseBloodPressure('300/100'), isNull);
    });
    test('warnings by severity', () {
      expect(bloodPressureWarning('118/76'), isNull);
      expect(bloodPressureWarning('150/92'), contains('limit adrenaline'));
      expect(bloodPressureWarning('185/100'), contains('defer elective'));
    });
  });

  group('prescription warnings', () {
    const amox = PrescriptionItem(drug: 'Amoxicillin 500 mg');
    const augmentin = PrescriptionItem(drug: 'Amoxicillin + Clavulanic acid 625 mg');
    const ibu = PrescriptionItem(drug: 'Ibuprofen 400 mg');
    const para = PrescriptionItem(drug: 'Paracetamol 650 mg');

    test('penicillin allergy flags amoxicillin and co-amoxiclav', () {
      final w = prescriptionWarnings([amox, augmentin, para], [const MedicalAlert(kind: 'allergy', description: 'Penicillin')]);
      expect(w, hasLength(2));
      expect(w.first, contains('allergic'));
    });

    test('blood thinner flags NSAIDs but not paracetamol', () {
      final w = prescriptionWarnings([ibu, para], [const MedicalAlert(kind: 'medication', description: 'Aspirin (blood thinner)')]);
      expect(w.single, contains('bleeding'));
    });

    test('no alerts, no warnings', () {
      expect(prescriptionWarnings([amox, ibu], const []), isEmpty);
      expect(prescriptionWarnings([para], [const MedicalAlert(kind: 'allergy', description: 'Sulfa drugs')]), isEmpty);
    });

    test('templates are well formed', () {
      expect(drugTemplates.every((d) => d.drug.isNotEmpty && d.frequency.isNotEmpty), isTrue);
    });
  });

  group('attachments', () {
    test('teeth parsing', () {
      expect(parseTeeth('26, 16 36;16').map((t) => t.fdi), [16, 26, 36]);
      expect(parseTeeth(''), isEmpty);
      expect(() => parseTeeth('16, 19, x'), throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('19, x'))));
    });

    test('file checks', () {
      expect(attachmentProblem(fileName: 'opg.JPG', sizeBytes: 1000), isNull);
      expect(attachmentProblem(fileName: 'scan.dcm', sizeBytes: 1000), isNull);
      expect(attachmentProblem(fileName: 'virus.exe', sizeBytes: 1000), isNotNull);
      expect(attachmentProblem(fileName: 'big.png', sizeBytes: maxAttachmentBytes + 1), contains('25 MB'));
      expect(attachmentProblem(fileName: 'empty.png', sizeBytes: 0), isNotNull);
      expect(mimeFromFileName('a.heic'), 'image/heic');
    });

    test('procedure codes map to chart conditions', () {
      expect(conditionForProcedure('rct'), ToothCondition.rootCanal);
      expect(conditionForProcedure('EXT'), ToothCondition.missing);
      expect(conditionForProcedure('SCL'), isNull);
    });
  });
}
