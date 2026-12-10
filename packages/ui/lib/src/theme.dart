import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';

/// Dantara design tokens. Calm clinical teal; every other colour carries meaning.
abstract final class DantaraColors {
  static const seed = Color(0xFF0F766E);

  // Odontogram: fixed clinical meanings, the same in light and dark.
  static const caries = Color(0xFFDC2626);
  static const restoration = Color(0xFF2563EB);
  static const planned = Color(0xFFF59E0B);
  static const completed = Color(0xFF16A34A);
  static const missing = Color(0xFF6B7280);
  static const toothFill = Color(0xFFFFFFFF);

  /// 4.2:1 on the white tooth, so an unmarked chart is still easy to read.
  static const toothStroke = Color(0xFF6B7F7B);
}

/// What a status means, independent of the screen showing it.
enum StatusTone { neutral, brand, waiting, active, success, danger }

/// A readable text colour and the tint behind it (at least 4.5:1).
@immutable
class ToneColors {
  const ToneColors(this.foreground, this.background);
  final Color foreground;
  final Color background;

  static ToneColors lerp(ToneColors a, ToneColors b, double t) =>
      ToneColors(Color.lerp(a.foreground, b.foreground, t)!, Color.lerp(a.background, b.background, t)!);
}

/// Status colours for the current brightness. Use [of] instead of `Colors.*`.
@immutable
class DantaraStatusColors extends ThemeExtension<DantaraStatusColors> {
  const DantaraStatusColors(this._tones);
  final Map<StatusTone, ToneColors> _tones;

  ToneColors operator [](StatusTone tone) => _tones[tone]!;

  static const light = DantaraStatusColors({
    StatusTone.neutral: ToneColors(Color(0xFF475569), Color(0xFFEEF2F6)),
    StatusTone.brand: ToneColors(Color(0xFF0F766E), Color(0xFFDDF3EF)),
    StatusTone.waiting: ToneColors(Color(0xFF8A4B00), Color(0xFFFFF0D6)),
    StatusTone.active: ToneColors(Color(0xFF5B3FB5), Color(0xFFEDE8FB)),
    StatusTone.success: ToneColors(Color(0xFF1B6B3A), Color(0xFFE0F3E6)),
    StatusTone.danger: ToneColors(Color(0xFFB3261E), Color(0xFFFCE8E6)),
  });

  static const dark = DantaraStatusColors({
    StatusTone.neutral: ToneColors(Color(0xFFCBD5E1), Color(0xFF27323D)),
    StatusTone.brand: ToneColors(Color(0xFF7FD8CB), Color(0xFF123B37)),
    StatusTone.waiting: ToneColors(Color(0xFFFFC46B), Color(0xFF452B05)),
    StatusTone.active: ToneColors(Color(0xFFC9B8FF), Color(0xFF33265F)),
    StatusTone.success: ToneColors(Color(0xFF8BD9A5), Color(0xFF143D24)),
    StatusTone.danger: ToneColors(Color(0xFFFFB4AB), Color(0xFF5A1A16)),
  });

  static DantaraStatusColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<DantaraStatusColors>() ?? (theme.brightness == Brightness.dark ? dark : light);
  }

  static StatusTone toneFor(AppointmentStatus s) => switch (s) {
    AppointmentStatus.booked => StatusTone.neutral,
    AppointmentStatus.confirmed => StatusTone.brand,
    AppointmentStatus.arrived => StatusTone.waiting,
    AppointmentStatus.inChair => StatusTone.active,
    AppointmentStatus.completed => StatusTone.success,
    AppointmentStatus.noShow => StatusTone.danger,
    AppointmentStatus.cancelled => StatusTone.neutral,
  };

  @override
  DantaraStatusColors copyWith({Map<StatusTone, ToneColors>? tones}) => DantaraStatusColors(tones ?? _tones);

  @override
  DantaraStatusColors lerp(DantaraStatusColors? other, double t) => other == null
      ? this
      : DantaraStatusColors({for (final k in StatusTone.values) k: ToneColors.lerp(this[k], other[k], t)});
}

abstract final class DantaraTheme {
  static ThemeData light() => _base(_light, DantaraStatusColors.light, canvas: const Color(0xFFF6F9F8));
  static ThemeData dark() => _base(_dark, DantaraStatusColors.dark, canvas: const Color(0xFF0D1715));

  static const radius = 12.0;

  static const _font = 'NotoSansUI';
  static const _fontFallback = ['NotoSansDevanagariUI', 'NotoSansTeluguUI'];
  static const _fontPackage = 'dantara_ui';

  static final _light = ColorScheme.fromSeed(seedColor: DantaraColors.seed).copyWith(
    primary: const Color(0xFF0F766E),
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFDDF3EF),
    onPrimaryContainer: const Color(0xFF0A4F4A),
    secondaryContainer: const Color(0xFFDDF3EF),
    onSecondaryContainer: const Color(0xFF0A4F4A),
    tertiary: const Color(0xFF8A4B00),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFFFF0D6),
    onTertiaryContainer: const Color(0xFF8A4B00),
    error: const Color(0xFFB3261E),
    onError: Colors.white,
    errorContainer: const Color(0xFFFCE8E6),
    onErrorContainer: const Color(0xFF8C1D18),
    surface: Colors.white,
    onSurface: const Color(0xFF12211F),
    onSurfaceVariant: const Color(0xFF51625F),
    outline: const Color(0xFF6B7F7B),
    outlineVariant: const Color(0xFFDCE5E3),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: const Color(0xFFF6F9F8),
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: const Color(0xFFE9F0EE),
    surfaceTint: Colors.transparent,
  );

  static final _dark = ColorScheme.fromSeed(seedColor: DantaraColors.seed, brightness: Brightness.dark).copyWith(
    primary: const Color(0xFF6FD3C5),
    onPrimary: const Color(0xFF00332E),
    primaryContainer: const Color(0xFF123B37),
    onPrimaryContainer: const Color(0xFFB5ECE3),
    secondaryContainer: const Color(0xFF123B37),
    onSecondaryContainer: const Color(0xFFB5ECE3),
    tertiary: const Color(0xFFFFC46B),
    onTertiary: const Color(0xFF452B05),
    tertiaryContainer: const Color(0xFF452B05),
    onTertiaryContainer: const Color(0xFFFFC46B),
    error: const Color(0xFFFFB4AB),
    onError: const Color(0xFF5A1A16),
    errorContainer: const Color(0xFF5A1A16),
    onErrorContainer: const Color(0xFFFFDAD6),
    surface: const Color(0xFF14211F),
    onSurface: const Color(0xFFE3ECEA),
    onSurfaceVariant: const Color(0xFFA3B5B1),
    outline: const Color(0xFF7F928E),
    outlineVariant: const Color(0xFF2C3B38),
    surfaceContainerLowest: const Color(0xFF0D1715),
    surfaceContainerLow: const Color(0xFF14211F),
    surfaceContainer: const Color(0xFF111D1B),
    surfaceContainerHigh: const Color(0xFF1A2926),
    surfaceContainerHighest: const Color(0xFF223330),
    surfaceTint: Colors.transparent,
  );

  /// Two weights only (the bundled ones): 400 to read, 600 to lead. Digits
  /// line up in columns so times and rupees can be compared down a list.
  static TextTheme _text(ColorScheme c) {
    // The family is set here too: component themes below copy these styles and
    // do not inherit ThemeData's font.
    TextStyle s(double size, double height, {bool strong = false, Color? color}) => TextStyle(
      fontFamily: _font,
      fontFamilyFallback: _fontFallback,
      package: _fontPackage,
      fontSize: size,
      height: height / size,
      letterSpacing: 0,
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      color: color ?? c.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return TextTheme(
      displayLarge: s(44, 52, strong: true),
      displayMedium: s(36, 44, strong: true),
      displaySmall: s(32, 40, strong: true),
      headlineLarge: s(28, 36, strong: true),
      headlineMedium: s(26, 34, strong: true),
      headlineSmall: s(22, 30, strong: true),
      titleLarge: s(20, 28, strong: true),
      titleMedium: s(16, 24, strong: true),
      titleSmall: s(14, 20, strong: true),
      bodyLarge: s(16, 24),
      bodyMedium: s(14, 20),
      bodySmall: s(13, 18, color: c.onSurfaceVariant),
      labelLarge: s(14, 20, strong: true),
      labelMedium: s(13, 18, strong: true),
      labelSmall: s(12, 16),
    );
  }

  static ThemeData _base(ColorScheme c, DantaraStatusColors status, {required Color canvas}) {
    final text = _text(c);
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    const buttonSize = Size(64, 48);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20);
    OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color, width: width),
    );

    return ThemeData(
      colorScheme: c,
      useMaterial3: true,
      fontFamily: _font,
      fontFamilyFallback: _fontFallback,
      package: _fontPackage,
      textTheme: text,
      scaffoldBackgroundColor: canvas,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [status],
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: c.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.surface,
        shape: rounded.copyWith(side: BorderSide(color: c.outlineVariant)),
      ),
      dividerTheme: DividerThemeData(color: c.outlineVariant, thickness: 1),
      listTileTheme: ListTileThemeData(iconColor: c.onSurfaceVariant),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        border: field(c.outline),
        enabledBorder: field(c.outline),
        disabledBorder: field(c.outlineVariant),
        focusedBorder: field(c.primary, 2),
        errorBorder: field(c.error),
        focusedErrorBorder: field(c.error, 2),
        hintStyle: TextStyle(color: c.onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize, padding: buttonPadding, shape: rounded),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: rounded,
          side: BorderSide(color: c.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), shape: rounded),
      ),
      segmentedButtonTheme: const SegmentedButtonThemeData(
        style: ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 2,
        highlightElevation: 3,
        shape: rounded.copyWith(borderRadius: BorderRadius.circular(16)),
        extendedTextStyle: text.labelLarge,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primaryContainer,
        side: BorderSide(color: c.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? c.primary : c.onSurfaceVariant),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? text.labelSmall!.copyWith(color: c.primary, fontWeight: FontWeight.w600)
              : text.labelSmall!.copyWith(color: c.onSurfaceVariant),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        selectedIconTheme: IconThemeData(color: c.primary),
        unselectedIconTheme: IconThemeData(color: c.onSurfaceVariant),
        selectedLabelTextStyle: text.titleSmall!.copyWith(color: c.primary),
        unselectedLabelTextStyle: text.bodyMedium!.copyWith(color: c.onSurfaceVariant),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.primary,
        unselectedLabelColor: c.onSurfaceVariant,
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.bodyMedium,
        dividerColor: c.outlineVariant,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        constraints: const BoxConstraints(maxWidth: 640),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bannerTheme: MaterialBannerThemeData(
        backgroundColor: status[StatusTone.waiting].background,
        contentTextStyle: text.bodyMedium!.copyWith(color: status[StatusTone.waiting].foreground),
      ),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded, width: null),
    );
  }
}

/// Breakpoints for adaptive layouts: phone, tablet (front desk), desktop web console.
enum ScreenSize {
  compact,
  medium,
  expanded;

  static ScreenSize of(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 600) return compact;
    if (w < 1024) return medium;
    return expanded;
  }
}
