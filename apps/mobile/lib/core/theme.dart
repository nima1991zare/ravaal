import 'package:flutter/material.dart';

abstract final class RavaalTokens {
  static const ink = Color(0xFF173042);
  static const teal = Color(0xFF187D73);
  static const saffron = Color(0xFFE7A928);
  static const ivory = Color(0xFFFBF8F1);
  static const charcoal = Color(0xFF172126);
  static const slate = Color(0xFF5B6870);
  static const success = Color(0xFF287A4B);
  static const warning = Color(0xFF9A6400);
  static const error = Color(0xFFB3261E);

  static const space4 = 4.0;
  static const space8 = 8.0;
  static const space12 = 12.0;
  static const space16 = 16.0;
  static const space24 = 24.0;
  static const space32 = 32.0;
  static const space40 = 40.0;
  static const space48 = 48.0;
  static const radius8 = 8.0;
  static const radius12 = 12.0;
  static const radius16 = 16.0;
  static const controlHeight = 48.0;
}

/// Semantic colours the Material [ColorScheme] has no slot for: the timeline
/// rail, the warning tone, and the palette projects and habits pick from.
@immutable
class RavaalPalette extends ThemeExtension<RavaalPalette> {
  const RavaalPalette({
    required this.canvas,
    required this.subtle,
    required this.rail,
    required this.warning,
    required this.onWarning,
    required this.success,
    required this.onSuccess,
    required this.accents,
  });

  final Color canvas;
  final Color subtle;
  final Color rail;
  final Color warning;
  final Color onWarning;
  final Color success;
  final Color onSuccess;

  /// Distinguishable hues for projects, habits and charts. The order is
  /// stable: a stored `colorIndex` must keep pointing at the same hue.
  final List<Color> accents;

  Color accent(int index) => accents[index.abs() % accents.length];

  static const _lightAccents = <Color>[
    Color(0xFF187D73),
    Color(0xFF2F6BB5),
    Color(0xFF8A4FB8),
    Color(0xFFB3552F),
    Color(0xFF287A4B),
    Color(0xFFB03A63),
    Color(0xFF5A5FB8),
    Color(0xFF8A6D1F),
  ];

  static const _darkAccents = <Color>[
    Color(0xFF4DB8AA),
    Color(0xFF7FB0EE),
    Color(0xFFC49BE8),
    Color(0xFFEE9E77),
    Color(0xFF6FC38D),
    Color(0xFFEE93B4),
    Color(0xFFA7A9EE),
    Color(0xFFDCBA6A),
  ];

  static const light = RavaalPalette(
    canvas: RavaalTokens.ivory,
    subtle: Color(0xFFF1F5F3),
    rail: Color(0xFFDCE4E0),
    warning: Color(0xFFFDF2DA),
    onWarning: RavaalTokens.warning,
    success: Color(0xFFE3F1E8),
    onSuccess: RavaalTokens.success,
    accents: _lightAccents,
  );

  static const dark = RavaalPalette(
    canvas: RavaalTokens.charcoal,
    subtle: Color(0xFF26343A),
    rail: Color(0xFF39484E),
    warning: Color(0xFF3A2F17),
    onWarning: Color(0xFFF2C877),
    success: Color(0xFF1D3529),
    onSuccess: Color(0xFF8FD3A9),
    accents: _darkAccents,
  );

  @override
  RavaalPalette copyWith({
    Color? canvas,
    Color? subtle,
    Color? rail,
    Color? warning,
    Color? onWarning,
    Color? success,
    Color? onSuccess,
    List<Color>? accents,
  }) {
    return RavaalPalette(
      canvas: canvas ?? this.canvas,
      subtle: subtle ?? this.subtle,
      rail: rail ?? this.rail,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      accents: accents ?? this.accents,
    );
  }

  @override
  RavaalPalette lerp(ThemeExtension<RavaalPalette>? other, double t) {
    if (other is! RavaalPalette) return this;
    return RavaalPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      rail: Color.lerp(rail, other.rail, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      accents: t < 0.5 ? accents : other.accents,
    );
  }
}

extension RavaalThemeContext on BuildContext {
  RavaalPalette get palette =>
      Theme.of(this).extension<RavaalPalette>() ?? RavaalPalette.light;

  ColorScheme get scheme => Theme.of(this).colorScheme;

  TextTheme get typography => Theme.of(this).textTheme;
}

ThemeData ravaalTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? RavaalPalette.dark : RavaalPalette.light;
  final scheme = dark
      ? const ColorScheme.dark(
          primary: Color(0xFF4DB8AA),
          onPrimary: RavaalTokens.charcoal,
          primaryContainer: Color(0xFF23423F),
          onPrimaryContainer: Color(0xFFB7E8E0),
          secondary: Color(0xFFF2BE55),
          onSecondary: RavaalTokens.charcoal,
          secondaryContainer: Color(0xFF3B3016),
          onSecondaryContainer: Color(0xFFF6DCA6),
          surface: Color(0xFF1F2B31),
          onSurface: Color(0xFFF5F7F4),
          onSurfaceVariant: Color(0xFFC2CCD0),
          error: Color(0xFFFFB4AB),
          onError: Color(0xFF690005),
          errorContainer: Color(0xFF43201D),
          onErrorContainer: Color(0xFFFFD9D5),
          outline: Color(0xFF839399),
          outlineVariant: Color(0xFF3B4A50),
          surfaceContainer: Color(0xFF26343A),
          surfaceContainerHighest: Color(0xFF2E3D43),
          inverseSurface: Color(0xFFF5F7F4),
          onInverseSurface: RavaalTokens.charcoal,
        )
      : const ColorScheme.light(
          primary: RavaalTokens.teal,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFDCEDE9),
          onPrimaryContainer: Color(0xFF0B463F),
          secondary: RavaalTokens.saffron,
          onSecondary: RavaalTokens.ink,
          secondaryContainer: Color(0xFFFCEFD3),
          onSecondaryContainer: Color(0xFF5A4207),
          surface: Colors.white,
          onSurface: RavaalTokens.ink,
          onSurfaceVariant: RavaalTokens.slate,
          error: RavaalTokens.error,
          onError: Colors.white,
          errorContainer: Color(0xFFFBE3E1),
          onErrorContainer: Color(0xFF6D1610),
          outline: Color(0xFF6B7979),
          outlineVariant: Color(0xFFD7DFDB),
          surfaceContainer: Color(0xFFF1F5F3),
          surfaceContainerHighest: Color(0xFFE7EDEA),
          inverseSurface: RavaalTokens.ink,
          onInverseSurface: RavaalTokens.ivory,
        );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.canvas,
    visualDensity: VisualDensity.standard,
    fontFamily: 'Vazirmatn',
  );
  final shape8 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(RavaalTokens.radius8),
  );
  final shape12 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(RavaalTokens.radius12),
  );
  final labelLarge = base.textTheme.labelLarge?.copyWith(
    fontFamily: 'Vazirmatn',
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
  return base.copyWith(
    extensions: [palette],
    textTheme: base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16, height: 1.6),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 16,
        height: 1.6,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.5,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: base.textTheme.labelMedium?.copyWith(
        fontSize: 13,
        height: 1.45,
        fontWeight: FontWeight.w500,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 28,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontFamily: 'Vazirmatn',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurfaceVariant,
      titleTextStyle: base.textTheme.bodyLarge?.copyWith(
        fontFamily: 'Vazirmatn',
      ),
      subtitleTextStyle: base.textTheme.bodySmall?.copyWith(
        fontFamily: 'Vazirmatn',
        color: scheme.onSurfaceVariant,
      ),
      shape: shape12,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius12),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.primary.withValues(alpha: 0.14),
      indicatorShape: shape12,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => base.textTheme.labelMedium?.copyWith(
          fontFamily: 'Vazirmatn',
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.14),
      indicatorShape: shape12,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surface,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: scheme.outlineVariant),
      shape: shape8,
      labelStyle: base.textTheme.labelLarge?.copyWith(fontFamily: 'Vazirmatn'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(0, RavaalTokens.controlHeight),
        ),
        shape: WidgetStatePropertyAll(shape12),
        textStyle: WidgetStatePropertyAll(labelLarge),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.canvas,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(RavaalTokens.radius16),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius16),
      ),
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontFamily: 'Vazirmatn',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        fontFamily: 'Vazirmatn',
        fontSize: 15,
        color: scheme.onInverseSurface,
      ),
      shape: shape12,
      insetPadding: const EdgeInsets.all(RavaalTokens.space16),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(RavaalTokens.radius8),
      ),
      textStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        color: scheme.onInverseSurface,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: palette.rail,
      circularTrackColor: palette.rail,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: scheme.outline, width: 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, RavaalTokens.controlHeight),
        shape: shape12,
        textStyle: labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, RavaalTokens.controlHeight),
        side: BorderSide(color: scheme.outline),
        shape: shape12,
        textStyle: labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, RavaalTokens.controlHeight),
        shape: shape8,
        textStyle: labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RavaalTokens.radius16),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size.square(48)),
    ),
  );
}
