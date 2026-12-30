import 'package:material_ui/material_ui.dart';

/// Brand constants that stay consistent across light and dark themes.
class Brand {
  static const Color indigo = Color(0xFF5B5BD6);
  static const Color indigoBright = Color(0xFF7C7DF8);
  static const Color violet = Color(0xFF8B5CF6);
  static const Color coral = Color(0xFFF26B5B);
  static const Color sidebar = Color(0xFF11141C);
  static const Color sidebarTop = Color(0xFF171B26);
  static const Color sidebarText = Color(0xFFF4F6FB);
  static const Color sidebarMuted = Color(0xFF8F97AB);
  static const Color sidebarAccent = Color(0xFFA9AAFF);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF7A5AF8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient avatarGradient = LinearGradient(
    colors: [Color(0xFFF26B5B), Color(0xFFF0A04B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Extra semantic colours that don't exist in [ColorScheme].
@immutable
class CalendarColors extends ThemeExtension<CalendarColors> {
  const CalendarColors({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.surfaceHover,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.primary,
    required this.primarySoft,
    required this.accent,
    required this.danger,
    required this.success,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color surfaceHover;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color primary;
  final Color primarySoft;
  final Color accent;
  final Color danger;
  final Color success;

  static const CalendarColors light = CalendarColors(
    canvas: Color(0xFFF6F5F2),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFF8F7F4),
    surfaceHover: Color(0xFFF0EEE9),
    border: Color(0xFFE5E2DC),
    borderStrong: Color(0xFFD4D0C8),
    textPrimary: Color(0xFF181B24),
    textSecondary: Color(0xFF5F6676),
    textTertiary: Color(0xFF8C92A0),
    primary: Color(0xFF5051CF),
    primarySoft: Color(0xFFE8E8FF),
    accent: Color(0xFFF26B5B),
    danger: Color(0xFFD9464F),
    success: Color(0xFF12A17B),
  );

  static const CalendarColors dark = CalendarColors(
    canvas: Color(0xFF090B10),
    surface: Color(0xFF11151D),
    surfaceMuted: Color(0xFF191E28),
    surfaceHover: Color(0xFF202632),
    border: Color(0xFF252D3A),
    borderStrong: Color(0xFF344050),
    textPrimary: Color(0xFFF4F6FB),
    textSecondary: Color(0xFFA2AABE),
    textTertiary: Color(0xFF70798F),
    primary: Color(0xFF8586FF),
    primarySoft: Color(0xFF242553),
    accent: Color(0xFFFF8A76),
    danger: Color(0xFFFF6B70),
    success: Color(0xFF34D399),
  );

  @override
  CalendarColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceMuted,
    Color? surfaceHover,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? primary,
    Color? primarySoft,
    Color? accent,
    Color? danger,
    Color? success,
  }) {
    return CalendarColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      accent: accent ?? this.accent,
      danger: danger ?? this.danger,
      success: success ?? this.success,
    );
  }

  @override
  CalendarColors lerp(CalendarColors? other, double t) {
    if (other == null) return this;
    return CalendarColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

extension CalendarThemeContext on BuildContext {
  CalendarColors get colors =>
      Theme.of(this).extension<CalendarColors>() ?? CalendarColors.light;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Lifts category colours slightly on dark surfaces for better contrast.
  Color categoryForeground(Color color) {
    if (!isDark) return color;
    return Color.lerp(color, Colors.white, 0.24)!;
  }

  /// A tinted surface that sits on top of [colors.surface].
  Color categoryTint(Color color, {double lightAlpha = 0.13, double darkAlpha = 0.20}) {
    return Color.alphaBlend(
      color.withValues(alpha: isDark ? darkAlpha : lightAlpha),
      colors.surface,
    );
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(Brightness.light, CalendarColors.light);

  static ThemeData dark() => _build(Brightness.dark, CalendarColors.dark);

  static ThemeData _build(Brightness brightness, CalendarColors colors) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: Colors.white,
      primaryContainer: colors.primarySoft,
      onPrimaryContainer: colors.primary,
      secondary: colors.accent,
      onSecondary: Colors.white,
      secondaryContainer: isDark ? const Color(0xFF3A201D) : const Color(0xFFFFE8E4),
      onSecondaryContainer: colors.accent,
      tertiary: colors.success,
      onTertiary: Colors.white,
      error: colors.danger,
      onError: Colors.white,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceContainerLowest: colors.surface,
      surfaceContainerLow: colors.surfaceMuted,
      surfaceContainer: colors.surfaceMuted,
      surfaceContainerHigh: colors.surfaceHover,
      surfaceContainerHighest: colors.surfaceHover,
      outline: colors.borderStrong,
      outlineVariant: colors.border,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: isDark ? const Color(0xFFF4F6FB) : const Color(0xFF181B24),
      onInverseSurface: isDark ? const Color(0xFF181B24) : const Color(0xFFF4F6FB),
      inversePrimary: colors.primary,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.canvas,
      canvasColor: colors.surface,
      fontFamily: 'PlusJakartaSans',
      splashFactory: InkRipple.splashFactory,
      extensions: <ThemeExtension<dynamic>>[colors],
    );

    final textTheme = base.textTheme
        .apply(
          fontFamily: 'PlusJakartaSans',
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
        )
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: 'InstrumentSerif',
            fontSize: 58,
            height: 1.0,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.5,
            color: colors.textPrimary,
          ),
          displayMedium: TextStyle(
            fontFamily: 'InstrumentSerif',
            fontSize: 44,
            height: 1.02,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.3,
            color: colors.textPrimary,
          ),
          displaySmall: TextStyle(
            fontFamily: 'InstrumentSerif',
            fontSize: 34,
            height: 1.05,
            fontWeight: FontWeight.w400,
            color: colors.textPrimary,
          ),
          headlineMedium: TextStyle(
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: colors.textPrimary,
          ),
          headlineSmall: TextStyle(
            fontSize: 19,
            height: 1.25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: colors.textPrimary,
          ),
          titleLarge: TextStyle(
            fontSize: 17,
            height: 1.3,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            color: colors.textPrimary,
          ),
          titleMedium: TextStyle(
            fontSize: 14.5,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
          titleSmall: TextStyle(
            fontSize: 13,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
          bodyLarge: TextStyle(
            fontSize: 15,
            height: 1.45,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
          bodyMedium: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
          bodySmall: TextStyle(
            fontSize: 12,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
          labelLarge: TextStyle(
            fontSize: 13.5,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
          labelMedium: TextStyle(
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
          labelSmall: TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            color: colors.textSecondary,
          ),
        );

    final roundedField = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.border),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      dividerColor: colors.border,
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: colors.textSecondary, size: 20),
      splashColor: colors.primary.withValues(alpha: 0.08),
      highlightColor: colors.primary.withValues(alpha: 0.04),
      hoverColor: colors.primary.withValues(alpha: 0.05),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceMuted,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          color: colors.textTertiary,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        prefixIconColor: colors.textSecondary,
        suffixIconColor: colors.textSecondary,
        labelStyle: TextStyle(
          color: colors.textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        floatingLabelStyle: TextStyle(
          color: colors.primary,
          fontWeight: FontWeight.w700,
        ),
        border: roundedField,
        enabledBorder: roundedField,
        disabledBorder: roundedField,
        focusedBorder: roundedField.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 1.6),
        ),
        errorBorder: roundedField.copyWith(
          borderSide: BorderSide(color: colors.danger, width: 1.2),
        ),
        focusedErrorBorder: roundedField.copyWith(
          borderSide: BorderSide(color: colors.danger, width: 1.6),
        ),
        errorStyle: TextStyle(
          color: colors.danger,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: colors.primary.withValues(alpha: 0.35),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.borderStrong),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colors.textTertiary.withValues(alpha: 0.5)
                : colors.textSecondary,
          ),
          overlayColor: WidgetStateProperty.all(
            colors.primary.withValues(alpha: 0.08),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.55 : 0.18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
        textStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF2A3142) : const Color(0xFF1B202B),
        contentTextStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: const Color(0xFFA9AAFF),
        behavior: SnackBarBehavior.floating,
        elevation: 10,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2B3243) : const Color(0xFF1B202B),
          borderRadius: BorderRadius.circular(9),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        headerBackgroundColor: colors.primary,
        headerForegroundColor: Colors.white,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.textTertiary.withValues(alpha: 0.45);
          }
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return Colors.transparent;
        }),
        todayBorder: BorderSide(color: colors.primary, width: 1.4),
        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.primary;
        }),
        weekdayStyle: TextStyle(
          color: colors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.textPrimary;
        }),
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return Colors.transparent;
        }),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: colors.textSecondary),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: colors.primary),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        hourMinuteColor: colors.primarySoft,
        hourMinuteTextColor: colors.primary,
        dialBackgroundColor: colors.surfaceMuted,
        dialHandColor: colors.primary,
        dialTextColor: colors.textPrimary,
        entryModeIconColor: colors.primary,
        dayPeriodColor: colors.primarySoft,
        dayPeriodTextColor: colors.primary,
        dayPeriodBorderSide: BorderSide(color: colors.border),
        helpTextStyle: TextStyle(
          color: colors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: colors.textSecondary),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: colors.primary),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.primary,
        selectionColor: colors.primary.withValues(alpha: 0.22),
        selectionHandleColor: colors.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(8),
        crossAxisMargin: 2,
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => colors.textTertiary.withValues(
            alpha: states.contains(WidgetState.hovered) || states.contains(WidgetState.dragged)
                ? 0.55
                : 0.28,
          ),
        ),
      ),
    );
  }
}
