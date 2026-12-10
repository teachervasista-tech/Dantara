import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import '../patients/patient_picker.dart';

enum BookingKind { normal, walkIn }

/// Opens the booking sheet. Returns the booked appointment, or null if cancelled.
Future<Appointment?> showBookingSheet(
  BuildContext context, {
  BookingKind kind = BookingKind.normal,
  Patient? patient,
  String? patientId,
  DateTime? day,
  DateTime? start,
  Chair? chair,
  StaffMember? dentist,
  String? procedureName,
  Recall? recall,
  WaitlistEntry? waitlistEntry,
}) => showModalBottomSheet<Appointment>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => BookingSheet(
    kind: kind,
    patient: patient,
    patientId: patientId ?? recall?.patientId ?? waitlistEntry?.patientId,
    day: day,
    start: start,
    chair: chair,
    dentist: dentist,
    procedureName: procedureName ?? recall?.reason ?? waitlistEntry?.procedureName,
    recall: recall,
    waitlistEntry: waitlistEntry,
  ),
);

class BookingSheet extends ConsumerStatefulWidget {
  const BookingSheet({
    super.key,
    required this.kind,
    this.patient,
    this.patientId,
    this.day,
    this.start,
    this.chair,
    this.dentist,
    this.procedureName,
    this.recall,
    this.waitlistEntry,
  });

  final BookingKind kind;
  final Patient? patient;
  final String? patientId;
  final DateTime? day;
  final DateTime? start;
  final Chair? chair;
  final StaffMember? dentist;
  final String? procedureName;
  final Recall? recall;
  final WaitlistEntry? waitlistEntry;

  @override
  ConsumerState<BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<BookingSheet> {
  Patient? _patient;
  late DateTime _day;
  DateTime? _start;
  Chair? _chair;
  StaffMember? _dentist;
  Procedure? _procedure;
  int _minutes = 30;
  final _notes = TextEditingController();
  var _saving = false;
  var _initialised = false;

  bool get _walkIn => widget.kind == BookingKind.walkIn;
  DateTime get _now => ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    _patient = widget.patient;
    _day = dateOnly(widget.day ?? widget.start ?? ref.read(clockProvider)());
    _start = widget.start;
    _chair = widget.chair;
    _dentist = widget.dentist;
    if (_patient == null && widget.patientId != null) {
      ref.read(repositoryProvider).getPatient(widget.patientId!).then((p) {
        if (mounted) setState(() => _patient = p);
      });
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  /// One-time defaults once chairs, dentists and the catalogue have loaded.
  void _initDefaults(
    List<Chair> chairs,
    List<StaffMember> dentists,
    List<Procedure> procedures,
    List<Appointment> appts,
  ) {
    if (_initialised) return;
    _initialised = true;
    _procedure = procedures.where((p) => p.name == widget.procedureName).firstOrNull;
    if (_procedure != null) _minutes = _procedure!.minutes;
    _dentist ??= dentists.firstOrNull;
    if (_walkIn) {
      final soonest = soonestFreeChair(
        now: _now,
        chairs: chairs,
        appointments: appts,
        length: Duration(minutes: _minutes),
        hours: ref.read(hoursProvider),
      );
      _chair = soonest?.chair ?? chairs.firstOrNull;
      _start = soonest?.start;
    }
    if (_chair == null && _start != null) {
      // Booking from the dentist view: pick a chair that is free at that time.
      final end = _start!.add(Duration(minutes: _minutes));
      _chair = chairs
          .where((c) => findChairConflict(appts, chairId: c.id, start: _start!, end: end) == null)
          .firstOrNull;
    }
    _chair ??= chairs.firstOrNull;
  }

  Future<void> _save() async {
    final patient = _patient;
    if (patient == null || _chair == null || _start == null) return;
    setState(() => _saving = true);
    final repo = ref.read(repositoryProvider);
    try {
      final a = await repo.book(
        NewAppointment(
          patientId: patient.id,
          startsAt: _start!,
          minutes: _minutes,
          chair: _chair!,
          dentist: _dentist,
          procedure: _procedure,
          source: _walkIn ? AppointmentSource.walkIn : AppointmentSource.staff,
          status: _walkIn ? AppointmentStatus.arrived : AppointmentStatus.booked,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          recallId: widget.recall?.id,
        ),
      );
      if (widget.waitlistEntry != null) await repo.resolveWaitlist(widget.waitlistEntry!.id);
      invalidateSchedule(ref);
      if (mounted) Navigator.pop(context, a);
    } on SlotConflictException catch (e) {
      invalidateSchedule(ref);
      if (!mounted) return;
      setState(() => _start = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr.pickAnotherTime(trCore('$e'))),
          action: SnackBarAction(
            label: tr.addToWaitlist,
            onPressed: () async {
              await repo.addToWaitlist(patientId: patient.id, procedure: _procedure, note: _notes.text.trim());
              invalidateSchedule(ref);
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chairs = ref.watch(chairsProvider).value;
    final dentists = ref.watch(dentistsProvider).value;
    final procedures = ref.watch(proceduresProvider).value;
    final appts = ref.watch(dayAppointmentsProvider(_day)).value;
    final hours = ref.watch(hoursProvider);
    if (chairs == null || dentists == null || procedures == null || appts == null) {
      return const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()));
    }
    _initDefaults(chairs, dentists, procedures, appts);
    final text = Theme.of(context).textTheme;
    final isToday = dateOnly(_now) == _day;
    final slots = _chair == null
        ? const <DateTime>[]
        : freeSlots(
            day: _day,
            appointments: appts,
            chairId: _chair!.id,
            length: Duration(minutes: _minutes),
            hours: hours,
            notBefore: isToday ? _now : null,
          );
    final durations = {15, 20, 30, 45, 60, 90, 120, _minutes}.toList()..sort();

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _walkIn ? tr.walkIn : (widget.recall != null ? tr.bookRecall : tr.bookAppointment),
              style: text.titleLarge,
            ),
            const SizedBox(height: 12),
            if (_patient == null)
              PatientPicker(onSelected: (p) => setState(() => _patient = p))
            else
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(_patient!.fullName),
                  subtitle: Text('${_patient!.code} · ${_patient!.phone}'),
                  trailing: widget.patient == null && widget.patientId == null
                      ? IconButton(
                          tooltip: tr.changePatient,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _patient = null),
                        )
                      : null,
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<Procedure?>(
                    key: const Key('booking-procedure'),
                    initialValue: _procedure,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr.procedure),
                    items: [
                      DropdownMenuItem(value: null, child: Text(tr.notDecided)),
                      for (final p in procedures)
                        DropdownMenuItem(
                          value: p,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (p) => setState(() {
                      _procedure = p;
                      if (p != null) _minutes = p.minutes;
                      if (!_walkIn) _start = null;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('booking-minutes-$_minutes'),
                    initialValue: _minutes,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr.length),
                    items: [for (final m in durations) DropdownMenuItem(value: m, child: Text(tr.minutesCount(m)))],
                    onChanged: (m) => setState(() {
                      _minutes = m!;
                      _start = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<Chair>(
                    key: ValueKey('booking-chair-${_chair?.id}'),
                    initialValue: _chair,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr.chair),
                    items: [for (final c in chairs) DropdownMenuItem(value: c, child: Text(c.name))],
                    onChanged: (c) => setState(() {
                      _chair = c;
                      _start = null;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<StaffMember>(
                    initialValue: _dentist,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr.dentist),
                    items: [
                      for (final d in dentists)
                        DropdownMenuItem(
                          value: d,
                          child: Text(d.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (d) => setState(() => _dentist = d),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(tr.time(DateFormat('EEE d MMM').format(_day)), style: text.labelLarge)),
                if (!_walkIn)
                  TextButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(tr.changeDay),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _day,
                        firstDate: dateOnly(_now),
                        lastDate: dateOnly(_now).add(const Duration(days: 365)),
                      );
                      if (d != null) {
                        setState(() {
                          _day = d;
                          _start = null;
                        });
                      }
                    },
                  ),
              ],
            ),
            if (_walkIn && _start != null)
              Text(
                _start!.difference(_now).inMinutes > 0
                    ? tr.chairFreeAtIn(_chair!.name, timeFormat.format(_start!), _start!.difference(_now).inMinutes)
                    : tr.chairFreeAt(_chair!.name, timeFormat.format(_start!)),
              ),
            if (slots.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  hours.isOpenOn(_day)
                      ? tr.noFreeSlot(_chair?.name ?? tr.thisChair, _minutes)
                      : tr.clinicClosedOnThisDay,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in slots)
                        ChoiceChip(
                          key: Key('slot-${DateFormat('HH:mm').format(s)}'),
                          label: Text(timeFormat.format(s)),
                          selected: _start == s,
                          onSelected: (_) => setState(() => _start = s),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: InputDecoration(labelText: tr.notesOptional),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_patient != null && widget.waitlistEntry == null)
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(repositoryProvider)
                          .addToWaitlist(patientId: _patient!.id, procedure: _procedure, note: _notes.text.trim());
                      invalidateSchedule(ref);
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: Text(tr.addToWaitlist),
                  ),
                const Spacer(),
                FilledButton(
                  key: const Key('booking-save'),
                  onPressed: _saving || _patient == null || _start == null || _chair == null ? null : _save,
                  child: Text(_walkIn ? tr.checkIn : tr.book),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
