import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppRadius {
  static const double card = 28;
  static const double panel = 24;
  static const double inner = 18;
  static const double field = 18;
  static const double button = 20;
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
  static const double screen = 18;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Curve curve = Curves.easeOutCubic;
}

/// Prototype palette gradients and highlights.
abstract final class AppGradients {
  static const card = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFFFBF8F2)],
  );
  static const cardDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF253057), Color(0xFF1D2648)],
  );
  static const primary = LinearGradient(
    begin: Alignment(0.35, -1),
    end: Alignment(-0.35, 1),
    colors: [Color(0xFF4A6CC2), Color(0xFF3553A4)],
  );
  static const teal = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4CC0BD), Color(0xFF22888B)],
  );
  static const violet = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFBBA3EE), Color(0xFF7658BD)],
  );
  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFD97E), Color(0xFFDD9B1C)],
  );
  static const coral = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFA08E), Color(0xFFD9533D)],
  );
  static const blue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7896E4), Color(0xFF3553A4)],
  );
  static const heroDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4567BD), Color(0xFF26386F)],
  );
  static const progress = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF63D0CC), Color(0xFF2A9D9F), Color(0xFF1F7F83)],
  );
  static const night = RadialGradient(
    center: Alignment(0, -0.4),
    radius: 1.1,
    colors: [Color(0xFF33457F), Color(0xFF1B2444), Color(0xFF10152C)],
    stops: [0, 0.55, 1],
  );
}

class SubjectColor {
  const SubjectColor(this.name, this.color);

  final String name;
  final Color color;
}

const subjectColors = <SubjectColor>[
  SubjectColor('Violet', Color(0xFF8B6FD0)),
  SubjectColor('Teal', Color(0xFF22888B)),
  SubjectColor('Coral', Color(0xFFF0705A)),
  SubjectColor('Gold', Color(0xFFF2B63D)),
  SubjectColor('Blue', Color(0xFF3553A4)),
  SubjectColor('Rose', Color(0xFFC25B8E)),
];

Color subjectColor(int index) =>
    subjectColors[index.abs() % subjectColors.length].color;

Color subjectSoftColor(int index, bool isDark) {
  final c = subjectColor(index);
  return isDark ? c.withValues(alpha: 0.18) : c.withValues(alpha: 0.14);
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
    background: Color(0xFFFBF8F2),
    backgroundTop: Color(0xFFDCEDFB),
    backgroundBottom: Color(0xFFFBF8F2),
    surface: Color(0xFFFFFFFF),
    surfaceStrong: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFDDE3F0),
    ink: Color(0xFF1B2444),
    muted: Color(0xFF596184),
    faint: Color(0xFF8C94AE),
    accent: Color(0xFF22888B),
    accentDeep: Color(0xFF17696C),
    accentSoft: Color(0xFFD9EEEE),
    border: Color(0xFFE4E7F1),
    success: Color(0xFF22888B),
    successSoft: Color(0xFFD9EEEE),
    warning: Color(0xFFDD9B1C),
    warningSoft: Color(0xFFFFF0CA),
    danger: Color(0xFFD9533D),
    dangerSoft: Color(0xFFFCE5E0),
    nav: Color(0xFFF9FAFD),
    primary: Color(0xFF3553A4),
    shadow: Color(0xFF1B2444),
    isDark: false,
  );

  static const dark = StudiqPalette(
    background: Color(0xFF111831),
    backgroundTop: Color(0xFF263563),
    backgroundBottom: Color(0xFF111831),
    surface: Color(0xFF1D2648),
    surfaceStrong: Color(0xFF253057),
    surfaceMuted: Color(0xFF2A3358),
    ink: Color(0xFFF4F5FB),
    muted: Color(0xFFAAB2D0),
    faint: Color(0xFF7781A6),
    accent: Color(0xFF63D0CC),
    accentDeep: Color(0xFF63D0CC),
    accentSoft: Color(0xFF1E3350),
    border: Color(0xFF2C3558),
    success: Color(0xFF63D0CC),
    successSoft: Color(0xFF1E3350),
    warning: Color(0xFFFFD97E),
    warningSoft: Color(0xFF3B3220),
    danger: Color(0xFFFF8A75),
    dangerSoft: Color(0xFF3D2526),
    nav: Color(0xFF1D2648),
    primary: Color(0xFF3553A4),
    shadow: Color(0xFF060A18),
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

  /// Prototype clay card shadow (`--sh`).
  List<BoxShadow> get softShadow => palette.isDark
      ? [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.60),
            blurRadius: 22,
            spreadRadius: -8,
            offset: const Offset(6, 10),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(-1, -1),
          ),
        ]
      : [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.16),
            blurRadius: 22,
            spreadRadius: -8,
            offset: const Offset(6, 10),
          ),
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.09),
            blurRadius: 7,
            spreadRadius: -2,
            offset: const Offset(1, 2),
          ),
        ];

  List<BoxShadow> get navShadow => [
    BoxShadow(
      color: palette.shadow.withValues(alpha: palette.isDark ? 0.55 : 0.16),
      blurRadius: 30,
      spreadRadius: -6,
      offset: const Offset(0, 14),
    ),
  ];

  BoxDecoration clayDecoration({
    double radius = AppRadius.card,
    Color? color,
    Gradient? gradient,
    Color? borderColor,
  }) =>
      BoxDecoration(
        color: gradient == null
            ? (color ?? (palette.isDark ? palette.surface : palette.surfaceStrong))
            : null,
        gradient:
            gradient ??
            (color == null
                ? (palette.isDark ? AppGradients.cardDark : AppGradients.card)
                : null),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: softShadow,
      );
}

abstract final class AppTheme {
  static const String font = 'PlusJakartaSans';

  static ThemeData light() => _build(StudiqPalette.light, Brightness.light);
  static ThemeData dark() => _build(StudiqPalette.dark, Brightness.dark);

  static ThemeData _build(StudiqPalette palette, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: Colors.white,
      secondary: palette.accent,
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
      tertiary: palette.accent,
      onTertiary: Colors.white,
      tertiaryContainer: palette.accentSoft,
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
        fontSize: 38,
        height: 1.08,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.4,
        color: palette.ink,
      ),
      displayMedium: TextStyle(
        fontSize: 32,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
        color: palette.ink,
      ),
      headlineLarge: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.9,
        color: palette.ink,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: palette.ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: palette.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 17,
        height: 1.28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: palette.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        height: 1.32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: palette.ink,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: palette.ink,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.55,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: palette.muted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: palette.ink,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: palette.ink,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: palette.muted,
      ),
    );

    return base.copyWith(
      textTheme: text.apply(fontFamily: font),
      extensions: [palette],
      dividerColor: palette.border,
      cardColor: palette.surface,
      canvasColor: palette.surface,
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceStrong,
        modalBackgroundColor: palette.surfaceStrong,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceStrong,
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
          borderSide: BorderSide(color: palette.primary, width: 1.6),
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
        backgroundColor: Color(0xFF1B2444),
        contentTextStyle: text.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
              ? palette.primary
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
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
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(0, 52),
          side: BorderSide(color: palette.border, width: 1.4),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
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
        extendedTextStyle: const TextStyle(
          fontSize: 13.5,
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
        cursorColor: palette.primary,
        selectionColor: palette.primary.withValues(alpha: 0.22),
        selectionHandleColor: palette.primary,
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
