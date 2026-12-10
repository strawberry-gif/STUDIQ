import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppRadius {
  static const double card = 26;
  static const double panel = 22;
  static const double inner = 18;
  static const double field = 18;
  static const double button = 18;
  static const double pill = 999;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double screen = 20;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Curve curve = Curves.easeOutCubic;
}

class SubjectColor {
  const SubjectColor(this.name, this.color);

  final String name;
  final Color color;
}

const subjectColors = <SubjectColor>[
  SubjectColor('Violet', Color(0xFF6A55D8)),
  SubjectColor('Teal', Color(0xFF2B9C8D)),
  SubjectColor('Coral', Color(0xFFD9664F)),
  SubjectColor('Gold', Color(0xFFC08A2E)),
  SubjectColor('Blue', Color(0xFF4C7CCB)),
  SubjectColor('Rose', Color(0xFFC25B8E)),
  SubjectColor('Leaf', Color(0xFF5B9758)),
  SubjectColor('Indigo', Color(0xFF5361BE)),
  SubjectColor('Clay', Color(0xFFB26B4D)),
  SubjectColor('Slate', Color(0xFF66788A)),
];

Color subjectColor(int index) =>
    subjectColors[index.clamp(0, subjectColors.length - 1)].color;

Color subjectSoftColor(int index, bool isDark) {
  final c = subjectColor(index);
  return isDark ? c.withValues(alpha: 0.18) : c.withValues(alpha: 0.11);
}

@immutable
class StudiqPalette extends ThemeExtension<StudiqPalette> {
  const StudiqPalette({
    required this.background,
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.surface,
    required this.surfaceStrong,
    required this.surfaceMuted,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentDeep,
    required this.accentSoft,
    required this.border,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.nav,
    required this.primary,
    required this.shadow,
    required this.isDark,
  });

  final Color background;
  final Color backgroundTop;
  final Color backgroundBottom;
  final Color surface;
  final Color surfaceStrong;
  final Color surfaceMuted;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color accentDeep;
  final Color accentSoft;
  final Color border;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color nav;
  final Color primary;
  final Color shadow;
  final bool isDark;

  static const light = StudiqPalette(
    background: Color(0xFFF4F1FA),
    backgroundTop: Color(0xFFC9B6F2),
    backgroundBottom: Color(0xFFF4F1FA),
    surface: Color(0xCCFFFFFF),
    surfaceStrong: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFECE6F8),
    ink: Color(0xFF1E1336),
    muted: Color(0xFF6C6285),
    faint: Color(0xFFA196BA),
    accent: Color(0xFF7C55E0),
    accentDeep: Color(0xFF3B2475),
    accentSoft: Color(0xFFE7DEFA),
    border: Color(0xFFE1D8F2),
    success: Color(0xFF2F9468),
    successSoft: Color(0xFFDFF3E8),
    warning: Color(0xFFC4872E),
    warningSoft: Color(0xFFFBF0DA),
    danger: Color(0xFFDC4F3C),
    dangerSoft: Color(0xFFFBE4DF),
    nav: Color(0xFFFFFFFF),
    primary: Color(0xFF3B2475),
    shadow: Color(0xFF3B2475),
    isDark: false,
  );

  static const dark = StudiqPalette(
    background: Color(0xFF0F0820),
    backgroundTop: Color(0xFF3A2373),
    backgroundBottom: Color(0xFF0F0820),
    surface: Color(0x0EFFFFFF),
    surfaceStrong: Color(0xFF1D1338),
    surfaceMuted: Color(0x17FFFFFF),
    ink: Color(0xFFF3EEFC),
    muted: Color(0xFFA99CC4),
    faint: Color(0xFF7C6F99),
    accent: Color(0xFFB79BFF),
    accentDeep: Color(0xFFD0BDFF),
    accentSoft: Color(0xFF2E2058),
    border: Color(0x1CFFFFFF),
    success: Color(0xFF66D6A6),
    successSoft: Color(0xFF1B3A2D),
    warning: Color(0xFFF0BD6A),
    warningSoft: Color(0xFF3C3120),
    danger: Color(0xFFFF7B66),
    dangerSoft: Color(0xFF40241F),
    nav: Color(0xFF1A1033),
    primary: Color(0xFF8A5CF0),
    shadow: Color(0xFF000000),
    isDark: true,
  );

  @override
  StudiqPalette copyWith({
    Color? background,
    Color? backgroundTop,
    Color? backgroundBottom,
    Color? surface,
    Color? surfaceStrong,
    Color? surfaceMuted,
    Color? ink,
    Color? muted,
    Color? faint,
    Color? accent,
    Color? accentDeep,
    Color? accentSoft,
    Color? border,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? nav,
    Color? primary,
    Color? shadow,
    bool? isDark,
  }) {
    return StudiqPalette(
      background: background ?? this.background,
      backgroundTop: backgroundTop ?? this.backgroundTop,
      backgroundBottom: backgroundBottom ?? this.backgroundBottom,
      surface: surface ?? this.surface,
      surfaceStrong: surfaceStrong ?? this.surfaceStrong,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      accent: accent ?? this.accent,
      accentDeep: accentDeep ?? this.accentDeep,
      accentSoft: accentSoft ?? this.accentSoft,
      border: border ?? this.border,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      nav: nav ?? this.nav,
      primary: primary ?? this.primary,
      shadow: shadow ?? this.shadow,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  StudiqPalette lerp(ThemeExtension<StudiqPalette>? other, double t) {
    if (other is! StudiqPalette) return this;
    return StudiqPalette(
      background: Color.lerp(background, other.background, t)!,
      backgroundTop: Color.lerp(backgroundTop, other.backgroundTop, t)!,
      backgroundBottom: Color.lerp(
        backgroundBottom,
        other.backgroundBottom,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceStrong: Color.lerp(surfaceStrong, other.surfaceStrong, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      nav: Color.lerp(nav, other.nav, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension StudiqContext on BuildContext {
  StudiqPalette get palette => Theme.of(this).extension<StudiqPalette>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => palette.isDark;
  double get screenPadding => AppSpacing.screen;

  List<BoxShadow> get softShadow => palette.isDark
      ? const []
      : [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.22),
            blurRadius: 20,
            spreadRadius: -14,
            offset: const Offset(0, 8),
          ),
        ];
}

abstract final class AppTheme {
  static const String font = 'PlusJakartaSans';

  static ThemeData light() => _build(StudiqPalette.light, Brightness.light);
  static ThemeData dark() => _build(StudiqPalette.dark, Brightness.dark);

  static ThemeData _build(StudiqPalette palette, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: Colors.white,
      secondary: palette.accentDeep,
      onSecondary: Colors.white,
      error: palette.danger,
      onError: Colors.white,
      surface: palette.surfaceStrong,
      onSurface: palette.ink,
      surfaceContainerHighest: palette.surfaceMuted,
      onSurfaceVariant: palette.muted,
      outline: palette.border,
      outlineVariant: palette.border,
      shadow: palette.shadow,
      scrim: Colors.black,
      inverseSurface: palette.ink,
      onInverseSurface: palette.background,
      inversePrimary: palette.accentSoft,
      primaryContainer: palette.accentSoft,
      onPrimaryContainer: palette.ink,
      secondaryContainer: palette.surfaceMuted,
      onSecondaryContainer: palette.ink,
      tertiary: palette.success,
      onTertiary: Colors.white,
      tertiaryContainer: palette.successSoft,
      onTertiaryContainer: palette.ink,
      errorContainer: palette.dangerSoft,
      onErrorContainer: palette.ink,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: font,
      scaffoldBackgroundColor: palette.background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final text = TextTheme(
      displayLarge: TextStyle(
        fontFamily: font,
        fontSize: 38,
        height: 1.08,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.4,
        color: palette.ink,
      ),
      displayMedium: TextStyle(
        fontFamily: font,
        fontSize: 32,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
        color: palette.ink,
      ),
      headlineLarge: TextStyle(
        fontFamily: font,
        fontSize: 28,
        height: 1.14,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.9,
        color: palette.ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: font,
        fontSize: 23,
        height: 1.18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: palette.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: font,
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: palette.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: font,
        fontSize: 17,
        height: 1.28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        color: palette.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: font,
        fontSize: 15,
        height: 1.32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: palette.ink,
      ),
      titleSmall: TextStyle(
        fontFamily: font,
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: palette.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: font,
        fontSize: 15,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: font,
        fontSize: 13.5,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: font,
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: palette.muted,
      ),
      labelLarge: TextStyle(
        fontFamily: font,
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: palette.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: font,
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: palette.ink,
      ),
      labelSmall: TextStyle(
        fontFamily: font,
        fontSize: 10.5,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.9,
        color: palette.muted,
      ),
    );

    return base.copyWith(
      textTheme: text,
      extensions: [palette],
      dividerColor: palette.border,
      cardColor: palette.surface,
      canvasColor: palette.surface,
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceStrong,
        modalBackgroundColor: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceMuted.withValues(alpha: 0.55),
        hintStyle: text.bodyMedium?.copyWith(color: palette.faint),
        labelStyle: text.bodyMedium?.copyWith(color: palette.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: palette.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: palette.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: palette.danger, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.primary,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : palette.surfaceStrong,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.surfaceMuted,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(Colors.white),
        side: BorderSide(color: palette.faint, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.accent,
        linearTrackColor: palette.surfaceMuted,
        circularTrackColor: palette.surfaceMuted,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.surfaceMuted,
          disabledForegroundColor: palette.faint,
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: font,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(0, 52),
          side: BorderSide(color: palette.border, width: 1.4),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: font,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accent,
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: font,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: palette.ink),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        elevation: 6,
        highlightElevation: 6,
        extendedTextStyle: TextStyle(
          fontFamily: font,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
        shape: const StadiumBorder(),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.inner),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: palette.surfaceStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.accent,
        selectionColor: palette.accent.withValues(alpha: 0.22),
        selectionHandleColor: palette.accent,
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: const _StudiqPageTransitionsBuilder(),
          TargetPlatform.iOS: const _StudiqPageTransitionsBuilder(),
          TargetPlatform.windows: const _StudiqPageTransitionsBuilder(),
          TargetPlatform.macOS: const _StudiqPageTransitionsBuilder(),
          TargetPlatform.linux: const _StudiqPageTransitionsBuilder(),
        },
      ),
    );
  }
}

class _StudiqPageTransitionsBuilder extends PageTransitionsBuilder {
  const _StudiqPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

void applySystemChrome(Brightness brightness) {
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: brightness == Brightness.dark
          ? Brightness.dark
          : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
}
