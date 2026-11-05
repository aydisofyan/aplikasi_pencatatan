import 'package:flutter/material.dart';

/// Gaya "fintech kekinian": biru laut cerah, kartu membulat besar tanpa
/// bayangan berat, kartu utama bergradasi, dan font Plus Jakarta Sans.
/// Hijau untuk uang/tabungan, amber untuk peringatan anomali, merah kritis.
class AppColors {
  static const ocean = Color(0xFF1D4ED8);
  static const oceanBright = Color(0xFF2563EB);
  static const teal = Color(0xFF0891B2);
  static const ink = Color(0xFF0F172A);
  static const bgLight = Color(0xFFF3F6FB);
  static const bgDark = Color(0xFF0A0F1C);
  static const surfaceDark = Color(0xFF121A2B);
  static const lineLight = Color(0xFFE6EBF3);
  static const lineDark = Color(0xFF1F2A40);
}

const appFont = 'PlusJakartaSans';

/// Warna semantik tambahan yang tidak ada di ColorScheme Material.
/// Nilai light & dark dipilih terpisah agar kontras teks ≥ 4.5:1 di kedua mode.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color dangerContainer;
  final Color onDangerContainer;
  final Color hero;
  final Color heroEnd;
  final Color onHero;
  final Color waBubble;
  final Color onWaBubble;

  const StatusColors({
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.dangerContainer,
    required this.onDangerContainer,
    required this.hero,
    required this.heroEnd,
    required this.onHero,
    required this.waBubble,
    required this.onWaBubble,
  });

  /// Gradasi kartu utama (Beranda, saldo nelayan).
  LinearGradient get heroGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [hero, heroEnd],
  );

  static const light = StatusColors(
    success: Color(0xFF15803D),
    successContainer: Color(0xFFDCFCE7),
    onSuccessContainer: Color(0xFF14532D),
    warning: Color(0xFFB45309),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    dangerContainer: Color(0xFFFEE2E2),
    onDangerContainer: Color(0xFF7F1D1D),
    hero: Color(0xFF1E3A8A),
    heroEnd: Color(0xFF0E7490),
    onHero: Colors.white,
    waBubble: Color(0xFFDCF8C6),
    onWaBubble: Color(0xFF111B21),
  );

  static const dark = StatusColors(
    success: Color(0xFF4ADE80),
    successContainer: Color(0xFF14361F),
    onSuccessContainer: Color(0xFFBBF7D0),
    warning: Color(0xFFFBBF24),
    warningContainer: Color(0xFF3A2A06),
    onWarningContainer: Color(0xFFFDE68A),
    dangerContainer: Color(0xFF3B1212),
    onDangerContainer: Color(0xFFFECACA),
    hero: Color(0xFF1E3A8A),
    heroEnd: Color(0xFF155E75),
    onHero: Colors.white,
    waBubble: Color(0xFF005C4B),
    onWaBubble: Color(0xFFE9EDEF),
  );

  @override
  StatusColors copyWith() => this;

  @override
  StatusColors lerp(ThemeExtension<StatusColors>? other, double t) {
    if (other is! StatusColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension StatusColorsX on BuildContext {
  StatusColors get status => Theme.of(this).extension<StatusColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.oceanBright,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFF8AB4FF) : AppColors.ocean,
        onPrimary: dark ? const Color(0xFF0A1A3A) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF1C2F57)
            : const Color(0xFFE3ECFF),
        onPrimaryContainer: dark
            ? const Color(0xFFD6E3FF)
            : const Color(0xFF0B2A6B),
        secondaryContainer: dark
            ? const Color(0xFF123544)
            : const Color(0xFFDDF4FA),
        onSecondaryContainer: dark
            ? const Color(0xFFBDEBF7)
            : const Color(0xFF0B4A5C),
        tertiaryContainer: dark
            ? const Color(0xFF3A2A4F)
            : const Color(0xFFF1E8FF),
        onTertiaryContainer: dark
            ? const Color(0xFFEBDCFF)
            : const Color(0xFF4A2380),
        surface: dark ? AppColors.surfaceDark : Colors.white,
        onSurface: dark ? const Color(0xFFE7ECF5) : AppColors.ink,
        onSurfaceVariant: dark
            ? const Color(0xFF9AA8BF)
            : const Color(0xFF5B6B82),
        surfaceContainerHighest: dark
            ? const Color(0xFF1B2539)
            : const Color(0xFFEEF2F8),
        outlineVariant: dark ? AppColors.lineDark : AppColors.lineLight,
        error: dark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      );
  final background = dark ? AppColors.bgDark : AppColors.bgLight;
  final radius = BorderRadius.circular(16);
  final base = ThemeData(brightness: brightness, fontFamily: appFont);
  final text = base.textTheme
      .apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
        fontFamily: appFont,
      )
      .copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: scheme.onSurface,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: appFont,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: background,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: TextStyle(
        fontFamily: appFont,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: TextStyle(
        fontFamily: appFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: appFont,
        fontSize: 13,
        color: scheme.onSurfaceVariant,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: appFont,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: scheme.outlineVariant, width: 1.5),
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: TextStyle(
        fontFamily: appFont,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      selectedColor: scheme.primaryContainer,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    extensions: [dark ? StatusColors.dark : StatusColors.light],
  );
}
