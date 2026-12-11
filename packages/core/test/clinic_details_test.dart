import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  const now = ClinicProfile(clinicName: 'Smile Dental', branchName: 'Main', gstin: '29ABCDE1234F1Z5', invoicePrefix: 'SML');
  String? problem({String clinic = 'Smile Dental', String branch = 'Main', String address = '12 Example Road', String phone = '9876543210', String? role = 'owner'}) =>
      clinicDetailsProblem(
        current: now,
        updated: now.withDetails(clinicName: clinic, branchName: branch, address: address, phone: phone),
        actorRole: role,
      );

  test('who may change the letterhead', () {
    expect(problem(), isNull);
    expect(problem(role: 'manager'), isNull);
    expect(problem(role: 'manager', clinic: 'New name'), contains('Only an owner'));
    for (final role in ['dentist', 'assistant', 'front_desk', 'accountant', null]) {
      expect(problem(role: role), contains('Only an owner or a manager'), reason: '$role');
    }
  });

  test('everything is needed, in English letters, short enough to print', () {
    expect(problem(clinic: ' '), contains('Enter the clinic'));
    expect(problem(address: ''), contains('Enter the clinic'));
    expect(problem(address: 'ఇందిరానగర్'), contains('English letters'));
    expect(problem(address: 'x' * 201), contains('too long'));
  });

  test('one complete phone number', () {
    for (final ok in ['9876543210', '+91 98765 43210', '080 4000 0000', '(040) 2345-6789', '1800 123 4567']) {
      expect(problem(phone: ok), isNull, reason: ok);
    }
    for (final bad in ['', '4000 0000', '9876543210, 9876543211', '98765x3210', '+', '9876543210 / 11']) {
      expect(problem(phone: bad), contains('phone number'), reason: bad);
    }
  });

  test('an address typed on several lines becomes one; GST details stay', () {
    final p = now.withDetails(clinicName: ' Smile ', branchName: 'Main', address: ' 12 Example Road,\nIndiranagar \n\n Bengaluru 560038 ', phone: ' 1 ');
    expect(p.address, '12 Example Road, Indiranagar, Bengaluru 560038');
    expect((p.clinicName, p.phone, p.gstin, p.invoicePrefix), ('Smile', '1', now.gstin, 'SML'));
    expect((now.letterheadComplete, p.letterheadComplete), (false, true));
  });
}
