import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

/// A status as icon + word on a tint, so it never relies on colour alone.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone, this.icon});
  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = DantaraStatusColors.of(context)[tone];
    return Chip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: c.foreground),
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(color: c.foreground),
      labelPadding: EdgeInsets.only(left: icon == null ? 6 : 2, right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      backgroundColor: c.background,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

IconData statusIcon(AppointmentStatus s) => switch (s) {
  AppointmentStatus.booked => Icons.event_outlined,
  AppointmentStatus.confirmed => Icons.event_available_outlined,
  AppointmentStatus.arrived => Icons.hourglass_top,
  AppointmentStatus.inChair => Icons.airline_seat_recline_extra,
  AppointmentStatus.completed => Icons.check_circle_outline,
  AppointmentStatus.noShow => Icons.person_off_outlined,
  AppointmentStatus.cancelled => Icons.event_busy_outlined,
};

/// A headline number. With [onTap] it works as a filter and shows [selected].
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.icon,
    this.tone,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final String value;
  final String? note;
  final IconData? icon;
  final StatusTone? tone;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final c = tone == null ? null : DantaraStatusColors.of(context)[tone!];
    return Semantics(
      button: onTap != null,
      selected: onTap == null ? null : selected,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DantaraTheme.radius),
          side: BorderSide(
            color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: text.bodySmall),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value, style: text.headlineSmall),
                      ),
                      if (note != null)
                        Text(note!, style: text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (icon != null && c != null)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(8)),
                    child: Icon(icon, size: 18, color: c.foreground),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiles in equal columns and equal-height rows, as many as fit.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minTileWidth = 160, this.maxColumns = 4, this.gap = 12});
  final List<Widget> children;
  final double minTileWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = ((box.maxWidth + gap) ~/ (minTileWidth + gap)).clamp(1, maxColumns);
      return Column(
        children: [
          for (var i = 0; i < children.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) SizedBox(width: gap),
                      Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// A section title with an optional count and action.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.count, this.action});
  final String title;
  final int? count;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Flexible(
            child: Semantics(header: true, child: Text(title, style: text.titleMedium)),
          ),
          if (count != null) ...[const SizedBox(width: 8), Text('$count', style: text.bodySmall)],
          const Spacer(),
          ?action,
        ],
      ),
    );
  }
}

/// Nothing to show yet: says so and offers the next step.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, size: 28, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: 16),
              Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
              if (message != null) ...[
                const SizedBox(height: 4),
                Text(
                  message!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Something failed to load: plain words and, where possible, a way to retry.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Could not load this',
    this.retryLabel = 'Try again',
  });
  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_outlined,
    title: title,
    message: message,
    action: onRetry == null
        ? null
        : FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(retryLabel)),
  );
}

/// Initials in a soft circle ("Dr. Kavya Rao" is KR).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.radius = 18});
  final String name;
  final double radius;

  static String initials(String name) {
    final words = name
        .replaceFirst(RegExp(r'^(Dr|Mr|Mrs|Ms)\.?\s+', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'));
    final picked = words.length > 1 ? [words.first, words.last] : words;
    return picked.where((w) => w.isNotEmpty).map((w) => w.characters.first.toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        child: Text(
          initials(name),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}
