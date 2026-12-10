import 'dart:math' as math;

import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  for (final theme in [DantaraTheme.light(), DantaraTheme.dark()]) {
    group('${theme.brightness.name} colours', () {
      final status = theme.extension<DantaraStatusColors>()!;
      final c = theme.colorScheme;

      test('every status is readable on its tint, on cards and on the page', () {
        for (final tone in StatusTone.values) {
          for (final behind in [status[tone].background, c.surface, theme.scaffoldBackgroundColor]) {
            expect(contrast(status[tone].foreground, behind), greaterThanOrEqualTo(4.5), reason: '${tone.name} on $behind');
          }
        }
      });

      test('text, buttons and field outlines', () {
        for (final (name, fore, behind, min) in [
          ('text', c.onSurface, theme.scaffoldBackgroundColor, 4.5),
          ('quiet text', c.onSurfaceVariant, theme.scaffoldBackgroundColor, 4.5),
          ('button', c.onPrimary, c.primary, 4.5),
          ('link', c.primary, theme.scaffoldBackgroundColor, 4.5),
          ('tonal button', c.onSecondaryContainer, c.secondaryContainer, 4.5),
          ('destructive button', c.onError, c.error, 4.5),
          ('field outline', c.outline, c.surface, 3.0),
        ]) {
          expect(contrast(fore, behind), greaterThanOrEqualTo(min), reason: name);
        }
      });
    });
  }

  test('tooth outlines stand out on a white tooth', () {
    expect(contrast(DantaraColors.toothStroke, DantaraColors.toothFill), greaterThanOrEqualTo(3));
  });

  test('initials skip titles', () {
    expect(PersonAvatar.initials('Dr. Kavya Rao'), 'KR');
    expect(PersonAvatar.initials('Asha'), 'A');
    expect(PersonAvatar.initials(''), '');
  });
}
