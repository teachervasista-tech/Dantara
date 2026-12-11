import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  const owner = StaffMember(id: 'o1', name: 'Dr Meera', role: 'owner');
  const owner2 = StaffMember(id: 'o2', name: 'Dr Ravi', role: 'owner');
  const desk = StaffMember(id: 's1', name: 'Lakshmi', role: 'front_desk');

  group('invites', () {
    test('only owners and managers invite; only owners make owners', () {
      String? p(String role, String? actor) =>
          inviteProblem(email: 'a@b.in', name: 'Anu', role: role, actorRole: actor);
      expect(p('dentist', 'front_desk'), contains('Only an owner or a manager'));
      expect(p('front_desk', 'manager'), isNull);
      expect(p('dentist', 'manager'), onlyOwnersGiveClinicalAccess);
      expect(p('assistant', 'manager'), onlyOwnersGiveClinicalAccess);
      expect(p('dentist', 'owner'), isNull);
      expect(p('owner', 'manager'), contains('Only an owner can make'));
      expect(p('owner', 'owner'), isNull);
      expect(assignableRoles('manager'), ['manager', 'front_desk', 'accountant']);
      expect(assignableRoles('owner'), staffRoles);
    });

    test('checks email, name and duplicates', () {
      expect(inviteProblem(email: 'nope', name: 'A', role: 'dentist', actorRole: 'owner'), contains('email'));
      expect(inviteProblem(email: 'a@b.in', name: ' ', role: 'dentist', actorRole: 'owner'), contains('name'));
      final open = [
        StaffInvite(id: 'i', email: 'a@b.in', name: 'A', role: 'dentist', createdAt: DateTime(2026), expiresAt: DateTime(2027)),
      ];
      expect(inviteProblem(email: ' A@B.in ', name: 'A', role: 'dentist', actorRole: 'owner', openInvites: open),
          contains('already has an invitation'));
    });
  });

  group('staff changes', () {
    String? change(StaffMember from, StaffMember to, {String me = 'o1', String actor = 'owner', List<StaffMember>? all}) =>
        staffChangeProblem(current: from, updated: to, meId: me, actorRole: actor, everyone: all ?? [owner, desk]);

    test('nobody changes their own role or switches themselves off', () {
      expect(change(owner, owner.copyWith(active: false), all: [owner, owner2]), contains('your own role'));
      expect(change(owner, owner.copyWith(name: 'Dr Meera Iyer')), isNull);
    });

    test('the clinic keeps an active owner', () {
      expect(change(owner, owner.copyWith(role: 'dentist'), me: 'o2', all: [owner, desk]), contains('at least one active owner'));
      expect(change(owner, owner.copyWith(role: 'dentist'), me: 'o2', all: [owner, owner2, desk]), isNull);
    });

    test('managers cannot touch owners', () {
      expect(change(desk, desk.copyWith(role: 'owner'), me: 'm1', actor: 'manager'), contains('Only an owner'));
      expect(change(desk, desk.copyWith(active: false), me: 'm1', actor: 'manager'), isNull);
    });
  });

  test('managers do not give clinical access, but can correct details and switch people off', () {
    const dentist = StaffMember(id: 'd1', name: 'Dr Anu', role: 'dentist');
    String? change(StaffMember from, StaffMember to, {String actor = 'manager'}) =>
        staffChangeProblem(current: from, updated: to, meId: 'm1', actorRole: actor, everyone: [owner, dentist, desk]);
    expect(change(desk, desk.copyWith(role: 'assistant')), onlyOwnersGiveClinicalAccess);
    expect(change(dentist, dentist.copyWith(name: 'Dr Anu V')), isNull);
    expect(change(dentist, dentist.copyWith(active: false)), isNull);
    expect(change(dentist.copyWith(active: false), dentist), onlyOwnersGiveClinicalAccess);
    expect(change(dentist.copyWith(active: false), dentist, actor: 'owner'), isNull);
  });

  test('chair names are required and unique', () {
    const chairs = [Chair(id: 'c1', name: 'Chair 1'), Chair(id: 'c2', name: 'Chair 2')];
    expect(chairNameProblem('', chairs), isNotNull);
    expect(chairNameProblem('chair 2', chairs), contains('already'));
    expect(chairNameProblem('Chair 2', chairs, exceptId: 'c2'), isNull);
    expect(chairNameProblem('Surgery room', chairs), isNull);
  });

  group('opening hours', () {
    test('default hours are valid and round-trip through JSON', () {
      const h = ClinicHours();
      expect(h.problems(), isEmpty);
      expect(ClinicHours.fromJson(h.toJson()), h);
      expect(h.toJson(), {
        'sessions': [
          {'open': 540, 'close': 810},
          {'open': 990, 'close': 1260},
        ],
        'slot_minutes': 15,
        'closed_weekdays': [7],
      });
    });

    test('rejects overlapping, inverted, empty and always-closed hours', () {
      expect(const ClinicHours(sessions: []).problems(), contains('Add at least one session.'));
      expect(const ClinicHours(sessions: [(open: 600, close: 540)]).problems().single, contains('close after'));
      expect(const ClinicHours(sessions: [(open: 540, close: 800), (open: 780, close: 900)]).problems().single,
          contains('overlap'));
      expect(const ClinicHours(closedWeekdays: {1, 2, 3, 4, 5, 6, 7}).problems().single, contains('at least one day'));
      expect(const ClinicHours(slotMinutes: 7).problems().single, contains('slot length'));
    });

    test('a single long session is fine', () {
      const h = ClinicHours(sessions: [(open: 600, close: 1200)], slotMinutes: 30, closedWeekdays: {});
      expect(h.problems(), isEmpty);
      expect(h.openMinutesOn(DateTime(2026, 12, 13)), 600, reason: 'open on Sunday too');
    });
  });
}
