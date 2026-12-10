import 'dart:math' as math;

import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import 'appointment_sheet.dart';
import 'booking_sheet.dart';

enum GridMode { chairs, dentists }

const _pxPerMinute = 2.0;
const _gutter = 56.0;
const _headerHeight = 40.0;
const _minColumnWidth = 150.0;

class _GridColumn {
  const _GridColumn({required this.key, required this.label, required this.appointments, this.chair, this.dentist});
  final String key;
  final String label;
  final List<Appointment> appointments;
  final Chair? chair;
  final StaffMember? dentist;
}

/// Day view of the clinic: one column per chair (or dentist), time running down.
class DayGrid extends ConsumerStatefulWidget {
  const DayGrid({
    super.key,
    required this.day,
    required this.mode,
    required this.appointments,
    required this.chairs,
    required this.dentists,
  });

  final DateTime day;
  final GridMode mode;
  final List<Appointment> appointments;
  final List<Chair> chairs;
  final List<StaffMember> dentists;

  @override
  ConsumerState<DayGrid> createState() => _DayGridState();
}

class _DayGridState extends ConsumerState<DayGrid> {
  late final ScrollController _vertical;

  // The chair names sit above the grid and follow it sideways, while the time
  // column stays put.
  final _headers = ScrollController();
  final _across = ScrollController();

  @override
  void initState() {
    super.initState();
    final hours = ref.read(hoursProvider);
    final now = ref.read(clockProvider)();
    var offset = 0.0;
    if (dateOnly(now) == widget.day) {
      // Far enough back to show the names of visits under way.
      final minute = now.hour * 60 + now.minute - 75;
      offset = math.max(0, (minute - hours.firstMinute) * _pxPerMinute);
    }
    _vertical = ScrollController(initialScrollOffset: offset);
    _across.addListener(() {
      if (_headers.hasClients) _headers.jumpTo(_across.offset);
    });
  }

  @override
  void dispose() {
    _vertical.dispose();
    _headers.dispose();
    _across.dispose();
    super.dispose();
  }

  List<_GridColumn> _columns() {
    final visible = widget.appointments.where((a) => a.status != AppointmentStatus.cancelled).toList();
    if (widget.mode == GridMode.chairs) {
      final cols = [
        for (final c in widget.chairs)
          _GridColumn(
            key: c.id,
            label: c.name,
            chair: c,
            appointments: visible.where((a) => a.chairId == c.id).toList(),
          ),
      ];
      final unassigned = visible
          .where((a) => a.chairId == null || !widget.chairs.any((c) => c.id == a.chairId))
          .toList();
      if (unassigned.isNotEmpty) cols.add(_GridColumn(key: 'none', label: 'No chair', appointments: unassigned));
      return cols;
    }
    return [
      for (final d in widget.dentists)
        _GridColumn(
          key: d.id,
          label: d.name,
          dentist: d,
          appointments: visible.where((a) => a.dentistId == d.id).toList(),
        ),
      if (visible.any((a) => a.dentistId == null))
        _GridColumn(key: 'none', label: 'Unassigned', appointments: visible.where((a) => a.dentistId == null).toList()),
    ];
  }

  void _snack(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  DateTime _at(int minute) => DateTime(widget.day.year, widget.day.month, widget.day.day, minute ~/ 60, minute % 60);

  Future<void> _book(_GridColumn col, int minute) async {
    final hours = ref.read(hoursProvider);
    final start = _at(minute);
    if (!hours.fits(start, Duration(minutes: hours.slotMinutes))) {
      _snack('The clinic is closed at ${timeFormat.format(start)}.');
      return;
    }
    if (start.isBefore(ref.read(clockProvider)().subtract(const Duration(minutes: 15)))) {
      _snack('That time has passed. Use Walk-in for patients who are here now.');
      return;
    }
    await showBookingSheet(context, day: widget.day, start: start, chair: col.chair, dentist: col.dentist);
  }

  Future<void> _drop(_GridColumn col, Appointment a, int minute) async {
    final chair = col.chair;
    if (chair == null) return;
    final start = _at(minute);
    if (start == a.startsAt && chair.id == a.chairId) return;
    if (!ref.read(hoursProvider).fits(start, a.duration)) {
      _snack('${a.patientName} does not fit inside clinic hours at ${timeFormat.format(start)}.');
      return;
    }
    try {
      await ref.read(repositoryProvider).reschedule(a, start, chair);
      if (mounted) _snack('Moved ${a.patientName} to ${chair.name}, ${timeFormat.format(start)}.');
    } on SlotConflictException catch (e) {
      if (mounted) _snack('$e');
    } catch (e) {
      if (mounted) _snack(friendlyError(e));
    }
    if (mounted) invalidateSchedule(ref);
  }

  @override
  Widget build(BuildContext context) {
    final hours = ref.watch(hoursProvider);
    final now = ref.watch(clockProvider)();
    final columns = _columns();
    final height = (hours.lastMinute - hours.firstMinute) * _pxPerMinute;
    final scheme = Theme.of(context).colorScheme;

    if (!hours.isOpenOn(widget.day)) {
      return const EmptyState(
        icon: Icons.door_front_door_outlined,
        title: 'The clinic is closed on this day.',
        message: 'Opening days are in Settings → Chairs and opening hours.',
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final colWidth = math.max(_minColumnWidth, (box.maxWidth - _gutter) / math.max(1, columns.length));
        final today = dateOnly(now) == widget.day ? now : null;
        return Column(
          children: [
            SizedBox(
              height: _headerHeight,
              child: Row(
                children: [
                  const SizedBox(width: _gutter),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _headers,
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: Row(
                        children: [
                          for (final c in columns)
                            SizedBox(
                              width: colWidth,
                              child: Text(
                                '${c.label} · ${c.appointments.where((a) => a.status.blocksChair).length}',
                                style: Theme.of(context).textTheme.titleSmall,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Expanded(
              child: SingleChildScrollView(
                controller: _vertical,
                child: SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TimeGutter(hours: hours, height: height, now: today),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _across,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final c in columns)
                                _ColumnView(
                                  key: ValueKey('col-${c.key}'),
                                  column: c,
                                  width: colWidth,
                                  height: height,
                                  hours: hours,
                                  now: today,
                                  canDrop: widget.mode == GridMode.chairs && c.chair != null,
                                  onTapMinute: (m) => _book(c, m),
                                  onDrop: (a, m) => _drop(c, a, m),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimeGutter extends StatelessWidget {
  const _TimeGutter({required this.hours, required this.height, this.now});
  final ClinicHours hours;
  final double height;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final first = hours.firstMinute;
    final labels = <Widget>[];
    for (var m = (first + 59) ~/ 60 * 60; m < hours.lastMinute; m += 60) {
      final h = m ~/ 60;
      labels.add(
        Positioned(
          top: (m - first) * _pxPerMinute - 7,
          right: 6,
          child: Text(
            '${h == 12 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      );
    }
    if (now case final now?) {
      final minute = now.hour * 60 + now.minute;
      if (minute >= first && minute < hours.lastMinute) {
        final scheme = Theme.of(context).colorScheme;
        labels.add(
          Positioned(
            top: (minute - first) * _pxPerMinute - 10,
            right: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(color: scheme.error, borderRadius: BorderRadius.circular(6)),
              child: Text(
                DateFormat('h:mm').format(now),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onError),
              ),
            ),
          ),
        );
      }
    }
    return SizedBox(
      width: _gutter,
      height: height,
      child: Stack(clipBehavior: Clip.none, children: labels),
    );
  }
}

class _ColumnView extends StatefulWidget {
  const _ColumnView({
    super.key,
    required this.column,
    required this.width,
    required this.height,
    required this.hours,
    required this.now,
    required this.canDrop,
    required this.onTapMinute,
    required this.onDrop,
  });

  final _GridColumn column;
  final double width;
  final double height;
  final ClinicHours hours;
  final DateTime? now;
  final bool canDrop;
  final ValueChanged<int> onTapMinute;
  final void Function(Appointment, int) onDrop;

  @override
  State<_ColumnView> createState() => _ColumnViewState();
}

class _ColumnViewState extends State<_ColumnView> {
  final _areaKey = GlobalKey();

  int _minuteAt(double dy) {
    final h = widget.hours;
    final raw = h.firstMinute + (dy / _pxPerMinute).floor();
    final snapped = raw - (raw % h.slotMinutes);
    return snapped.clamp(h.firstMinute, h.lastMinute - h.slotMinutes);
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.hours;
    final scheme = Theme.of(context).colorScheme;
    final lanes = layoutLanes(widget.column.appointments);

    // The drop target wraps the whole column so drops that land on an existing
    // appointment still arrive here (and are reported as conflicts).
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: DragTarget<Appointment>(
        onWillAcceptWithDetails: (d) => widget.canDrop && !d.data.status.isTerminal,
        onAcceptWithDetails: (d) {
          final box = _areaKey.currentContext!.findRenderObject()! as RenderBox;
          widget.onDrop(d.data, _minuteAt(box.globalToLocal(d.offset).dy));
        },
        builder: (context, candidates, _) => Stack(
          key: _areaKey,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => widget.onTapMinute(_minuteAt(d.localPosition.dy)),
                child: CustomPaint(
                  painter: _GridPainter(
                    hours: h,
                    line: scheme.outlineVariant,
                    closed: scheme.surfaceContainerHighest,
                    highlight: candidates.isNotEmpty ? scheme.primary.withValues(alpha: 0.06) : null,
                  ),
                ),
              ),
            ),
            // Behind the appointments, so it never crosses a patient's name.
            if (widget.now case final now?)
              if (now.hour * 60 + now.minute >= h.firstMinute && now.hour * 60 + now.minute < h.lastMinute)
                Positioned(
                  top: (now.hour * 60 + now.minute - h.firstMinute) * _pxPerMinute,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: Container(height: 2, color: scheme.error)),
                ),
            for (final a in widget.column.appointments)
              Builder(
                builder: (context) {
                  final lane = lanes[a.id]!;
                  final laneWidth = (widget.width - 6) / lane.lanes;
                  final startMin = a.startsAt.hour * 60 + a.startsAt.minute;
                  final top = (startMin - h.firstMinute) * _pxPerMinute;
                  final blockHeight = math.max(22.0, a.duration.inMinutes * _pxPerMinute - 2);
                  return Positioned(
                    top: top + 1,
                    left: 3 + lane.lane * laneWidth,
                    width: laneWidth - 2,
                    height: blockHeight,
                    child: _AppointmentBlock(
                      appointment: a,
                      width: laneWidth - 2,
                      height: blockHeight,
                      draggable: widget.canDrop && !a.status.isTerminal,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentBlock extends StatelessWidget {
  const _AppointmentBlock({
    required this.appointment,
    required this.width,
    required this.height,
    required this.draggable,
  });
  final Appointment appointment;
  final double width;
  final double height;
  final bool draggable;

  @override
  Widget build(BuildContext context) {
    final body = _BlockBody(appointment: appointment, height: height);
    final tappable = GestureDetector(
      key: ValueKey('appt-${appointment.id}'),
      onTap: () => showAppointmentSheet(context, appointment),
      child: body,
    );
    if (!draggable) return tappable;
    return LongPressDraggable<Appointment>(
      data: appointment,
      delay: const Duration(milliseconds: 250),
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(width: width, height: height, child: body),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: body),
      child: tappable,
    );
  }
}

class _BlockBody extends StatelessWidget {
  const _BlockBody({required this.appointment, required this.height});
  final Appointment appointment;
  final double height;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final scheme = Theme.of(context).colorScheme;
    final colors = statusColors(context, a.status);
    final faded = a.status == AppointmentStatus.noShow;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(color: scheme.onSurface);
    final lineHeight = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final lines = math.max(1, (height - 4) ~/ lineHeight);
    return Opacity(
      opacity: faded ? 0.5 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(6),
          border: Border(left: BorderSide(color: colors.foreground, width: 4)),
        ),
        padding: const EdgeInsets.fromLTRB(6, 2, 4, 2),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: a.patientName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              TextSpan(
                text:
                    '\n${timeFormat.format(a.startsAt)} · ${statusLabel(a.status)}'
                    '${a.procedureName == null ? '' : '\n${a.procedureName}'}',
              ),
            ],
          ),
          style: style,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.hours, required this.line, required this.closed, this.highlight});
  final ClinicHours hours;
  final Color line;
  final Color closed;
  final Color? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final first = hours.firstMinute;
    double y(int minute) => (minute - first) * _pxPerMinute;

    if (highlight != null) canvas.drawRect(Offset.zero & size, Paint()..color = highlight!);

    // Shade the time between sessions (e.g. lunch break).
    final shade = Paint()..color = closed.withValues(alpha: 0.6);
    final sessions = [...hours.sessions]..sort((a, b) => a.open.compareTo(b.open));
    for (var i = 0; i + 1 < sessions.length; i++) {
      canvas.drawRect(Rect.fromLTRB(0, y(sessions[i].close), size.width, y(sessions[i + 1].open)), shade);
    }

    final thin = Paint()
      ..color = line.withValues(alpha: 0.4)
      ..strokeWidth = 0.5;
    final thick = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var m = first; m <= hours.lastMinute; m += hours.slotMinutes) {
      canvas.drawLine(Offset(0, y(m)), Offset(size.width, y(m)), m % 60 == 0 ? thick : thin);
    }
    canvas.drawLine(Offset.zero, Offset(0, size.height), thick);
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.highlight != highlight || old.hours != hours || old.line != line;
}
