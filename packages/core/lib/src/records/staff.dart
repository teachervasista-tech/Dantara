import 'package:meta/meta.dart';

import 'records.dart';

/// Staff roles, in the order they are offered.
const staffRoles = ['owner', 'manager', 'dentist', 'assistant', 'front_desk', 'accountant'];

const staffRoleLabels = {
  'owner': 'Owner',
  'manager': 'Manager',
  'dentist': 'Dentist',
  'assistant': 'Assistant',
  'front_desk': 'Front desk',
  'accountant': 'Accountant',
};

/// What each role may do, in plain words (shown when choosing a role).
const staffRoleDescriptions = {
  'owner': 'Everything, including the audit log and other owners',
  'manager': 'Staff, chairs, prices and settings; billing; no clinical notes',
  'dentist': 'Patients, visit notes, prescriptions, plans and billing',
  'assistant': 'Patients, charting, draft visit notes and plans; no signing or billing',
  'front_desk': 'Patients, appointments, payments and cash-up',
  'accountant': 'Bills, payments, refunds and reports; no clinical records',
};

String roleLabel(String role) => staffRoleLabels[role] ?? role;

/// Owners and managers run Settings → Staff, Chairs and opening hours.
bool canManageClinic(String? role) => role == 'owner' || role == 'manager';

/// Who may add photos, X-rays and documents; mirrors the write rule on the
/// `attachments` table.
bool canAddFiles(String? role) => role == 'owner' || role == 'dentist' || role == 'assistant';

/// Who may open visit notes, charts, prescriptions and files; mirrors the read
/// rules in the database.
bool canReadClinical(String? role) => role == 'owner' || role == 'dentist' || role == 'assistant';

/// Who may write prescriptions, and sign visit notes they are the dentist on.
bool canPrescribe(String? role) => role == 'owner' || role == 'dentist';

/// Who may record or withdraw a patient's consent.
bool canManageConsent(String? role) => staffRoles.contains(role) && role != 'accountant';

/// Why [me] can't sign a visit note by [dentistId], or null. The database
/// checks the same.
String? signingRefusal({required String? dentistId, required StaffMember me}) =>
    canPrescribe(me.role) && dentistId == me.id ? null : 'Only the treating dentist can sign this visit note.';

/// Roles [actorRole] may give to someone. Roles that open clinical records come
/// from an owner only, or a manager could give themselves one.
List<String> assignableRoles(String? actorRole) => [
      for (final r in staffRoles)
        if (actorRole == 'owner' || !canReadClinical(r)) r,
    ];

const onlyOwnersGiveClinicalAccess = 'Only an owner can give access to clinical records.';

/// Someone invited to join the clinic, who has not signed in yet.
@immutable
class StaffInvite {
  const StaffInvite({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.createdAt,
    required this.expiresAt,
    this.registrationNumber,
  });
  final String id;
  final String email;
  final String name;
  final String role;
  final String? registrationNumber;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);
}

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String normaliseEmail(String email) => email.trim().toLowerCase();

/// Why an invitation can't be sent yet, or null.
String? inviteProblem({
  required String email,
  required String name,
  required String role,
  required String? actorRole,
  Iterable<StaffInvite> openInvites = const [],
}) {
  if (!canManageClinic(actorRole)) return 'Only an owner or a manager can invite staff.';
  final e = normaliseEmail(email);
  if (!_email.hasMatch(e)) return 'Enter their email address, e.g. name@gmail.com.';
  if (name.trim().isEmpty) return 'Enter their name as it should appear in the app.';
  if (!staffRoles.contains(role)) return 'Choose a role.';
  if (role == 'owner' && actorRole != 'owner') return 'Only an owner can make someone an owner.';
  if (!assignableRoles(actorRole).contains(role)) return onlyOwnersGiveClinicalAccess;
  if (openInvites.any((i) => i.email == e)) return '$e already has an invitation waiting.';
  return null;
}

/// Why [updated] can't replace [current], or null. Mirrors the database guard.
String? staffChangeProblem({
  required StaffMember current,
  required StaffMember updated,
  required String meId,
  required String? actorRole,
  required Iterable<StaffMember> everyone,
}) {
  if (!canManageClinic(actorRole)) return 'Only an owner or a manager can change staff.';
  if (updated.name.trim().isEmpty) return 'Enter a name.';
  final touchesOwner = current.role == 'owner' || updated.role == 'owner';
  if (touchesOwner && actorRole != 'owner') return 'Only an owner can change an owner.';
  final gainsAccess = updated.role != current.role || (updated.active && !current.active);
  if (gainsAccess && !assignableRoles(actorRole).contains(updated.role)) return onlyOwnersGiveClinicalAccess;
  if (current.id == meId && (updated.role != current.role || !updated.active)) {
    return 'You cannot change your own role or switch yourself off. Ask another owner.';
  }
  final losesOwner = current.role == 'owner' && current.active && (updated.role != 'owner' || !updated.active);
  if (losesOwner && !everyone.any((s) => s.id != current.id && s.role == 'owner' && s.active)) {
    return 'The clinic needs at least one active owner.';
  }
  return null;
}

/// Why a chair can't be saved under [name], or null.
String? chairNameProblem(String name, Iterable<Chair> chairs, {String? exceptId}) {
  final n = name.trim();
  if (n.isEmpty) return 'Enter a name, e.g. Chair 3.';
  if (n.length > 40) return 'Keep the name under 40 characters.';
  if (chairs.any((c) => c.id != exceptId && c.name.trim().toLowerCase() == n.toLowerCase())) {
    return 'There is already a chair called $n.';
  }
  return null;
}
