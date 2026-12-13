import 'package:flutter/material.dart';

import 'maybe_colors.dart';

/// Font families bundled under assets/fonts.
class MaybeFonts {
  MaybeFonts._();

  static const String sans = 'Inter';
  static const String serif = 'Instrument Serif';
  static const String mono = 'JetBrains Mono';
}

/// Text styles that sit outside the Material text theme.
class MaybeText {
  MaybeText._();

  /// Small uppercase mono label: "PLAYING FROM", "SATURDAY EVENING".
  static const TextStyle eyebrow = TextStyle(
    fontFamily: MaybeFonts.mono,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.5,
    color: MaybeColors.muted,
  );

  /// Source, quality and time labels.
  static const TextStyle meta = TextStyle(
    fontFamily: MaybeFonts.mono,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    color: MaybeColors.muted,
  );

  /// Large serif screen title.
  static const TextStyle screenTitle = TextStyle(
    fontFamily: MaybeFonts.serif,
    fontSize: 36,
    height: 40 / 36,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.3,
    color: MaybeColors.paper,
  );
}

class AppTheme {
  AppTheme._();

  /// The Night Gallery theme. [accent] is the only colour that changes with
  /// the music; everything else is fixed.
  static ThemeData night({Color accent = MaybeColors.ember}) {
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: accent,
      onPrimary: MaybeColors.ink,
      primaryContainer:
          Color.alphaBlend(accent.withValues(alpha: 0.22), MaybeColors.ink),
      onPrimaryContainer: MaybeColors.paper,
      secondary: MaybeColors.paper,
      onSecondary: MaybeColors.ink,
      tertiary: accent,
      onTertiary: MaybeColors.ink,
      error: MaybeColors.error,
      onError: MaybeColors.ink,
      surface: MaybeColors.ink,
      onSurface: MaybeColors.paper,
      onSurfaceVariant: MaybeColors.muted,
      surfaceContainerLowest: MaybeColors.ink,
      surfaceContainerLow: const Color(0xFF141418),
      surfaceContainer: MaybeColors.surface,
      surfaceContainerHigh: MaybeColors.surfaceHigh,
      surfaceContainerHighest: const Color(0xFF2F2F37),
      outline: MaybeColors.chipBorder,
      outlineVariant: MaybeColors.hairline,
      inverseSurface: MaybeColors.paper,
      onInverseSurface: MaybeColors.ink,
    );

    const text = TextTheme(
      displayLarge: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 56,
          height: 1.05,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.5),
      displayMedium: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 44,
          height: 1.08,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.4),
      displaySmall: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 34,
          height: 1.12,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.3),
      headlineLarge: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 36,
          height: 1.1,
          fontWeight: FontWeight.w400),
      headlineMedium: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 28,
          height: 1.15,
          fontWeight: FontWeight.w400),
      headlineSmall: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 20,
          height: 1.3,
          fontWeight: FontWeight.w600),
      titleLarge: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 17,
          height: 1.3,
          fontWeight: FontWeight.w600),
      titleMedium: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 15,
          height: 1.35,
          fontWeight: FontWeight.w500),
      titleSmall: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 13,
          height: 1.35,
          fontWeight: FontWeight.w600),
      bodyLarge:
          TextStyle(fontFamily: MaybeFonts.sans, fontSize: 16, height: 1.5),
      bodyMedium:
          TextStyle(fontFamily: MaybeFonts.sans, fontSize: 14, height: 1.45),
      bodySmall: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 12,
          height: 1.35,
          color: MaybeColors.muted),
      labelLarge: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 14,
          fontWeight: FontWeight.w600),
      labelMedium: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 12,
          fontWeight: FontWeight.w500),
      labelSmall: TextStyle(
          fontFamily: MaybeFonts.sans,
          fontSize: 11,
          fontWeight: FontWeight.w500),
    );
    final textTheme = text.apply(
      bodyColor: MaybeColors.paper,
      displayColor: MaybeColors.paper,
    );

    const pill = StadiumBorder();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: MaybeFonts.sans,
      textTheme: textTheme,
      scaffoldBackgroundColor: MaybeColors.ink,
      canvasColor: MaybeColors.ink,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: const DividerThemeData(
          color: MaybeColors.hairline, thickness: 1, space: 1),
      appBarTheme: const AppBarTheme(
        backgroundColor: MaybeColors.ink,
        surfaceTintColor: Colors.transparent,
        foregroundColor: MaybeColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: MaybeFonts.serif,
          fontSize: 30,
          color: MaybeColors.paper,
        ),
      ),
      cardTheme: CardThemeData(
        color: MaybeColors.fill,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 20),
        minVerticalPadding: 8,
        iconColor: MaybeColors.muted,
        titleTextStyle: TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: MaybeColors.paper),
        subtitleTextStyle: TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 12,
            color: MaybeColors.muted),
      ),
      iconTheme: const IconThemeData(color: MaybeColors.paper),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MaybeColors.paper,
          foregroundColor: MaybeColors.ink,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: pill,
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MaybeColors.paper,
          foregroundColor: MaybeColors.ink,
          elevation: 0,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: pill,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MaybeColors.paper,
          side: const BorderSide(color: MaybeColors.chipBorder),
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: pill,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            foregroundColor: accent, minimumSize: const Size(44, 44)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: MaybeColors.paper,
        side: const BorderSide(color: MaybeColors.chipBorder),
        shape: pill,
        labelStyle: const TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: MaybeColors.paper),
        secondaryLabelStyle: const TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: MaybeColors.ink),
        checkmarkColor: MaybeColors.ink,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x14F4F1EA),
        hintStyle: const TextStyle(color: MaybeColors.muted),
        prefixIconColor: MaybeColors.muted,
        suffixIconColor: MaybeColors.muted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.transparent),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.2),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: MaybeColors.paper,
        unselectedLabelColor: MaybeColors.faint,
        indicatorColor: accent,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: MaybeColors.hairline,
        labelStyle: const TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 14,
            fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(
            fontFamily: MaybeFonts.sans,
            fontSize: 14,
            fontWeight: FontWeight.w500),
        tabAlignment: TabAlignment.start,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: MaybeColors.ink.withValues(alpha: 0.94),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? MaybeColors.paper
                  : MaybeColors.faint,
              size: 24,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: MaybeFonts.sans,
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? MaybeColors.paper
                  : MaybeColors.faint,
            )),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: MaybeColors.paper,
        inactiveTrackColor: MaybeColors.paper.withValues(alpha: 0.2),
        thumbColor: MaybeColors.paper,
        overlayColor: MaybeColors.paper.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: MaybeColors.hairline,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? MaybeColors.ink
                : MaybeColors.muted),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? accent
                : MaybeColors.surfaceHigh),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: MaybeColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: MaybeColors.faint,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: MaybeColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: MaybeColors.paper,
        contentTextStyle:
            TextStyle(fontFamily: MaybeFonts.sans, color: MaybeColors.ink),
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Kept for callers that still ask for a light or dark theme: the app is
  /// dark-first, so both return the Night Gallery theme.
  static ThemeData get lightTheme => night();
  static ThemeData get darkTheme => night();
}
