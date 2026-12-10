import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

/// Type scale: two weights (400, 500), 600 only for rare emphasis.
abstract final class DText {
  static const _base = TextStyle(fontFamily: DFonts.sans, color: DColors.text, letterSpacing: 0);

  static final display = _base.copyWith(fontSize: 32, height: 1.15, fontWeight: FontWeight.w500, letterSpacing: -0.4);
  static final title = _base.copyWith(fontSize: 24, height: 1.2, fontWeight: FontWeight.w500);
  static final heading = _base.copyWith(fontSize: 18, height: 1.3, fontWeight: FontWeight.w500);
  static final body = _base.copyWith(fontSize: 15, height: 1.45, fontWeight: FontWeight.w400);
  static final bodyStrong = body.copyWith(fontWeight: FontWeight.w500);
  static final secondary = _base.copyWith(fontSize: 14, height: 1.45, color: DColors.textSecondary);
  static final caption = _base.copyWith(fontSize: 13, height: 1.4, color: DColors.textMuted);
  static final label = _base.copyWith(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: DColors.textSecondary);

  /// Figures: mono with tabular numbers.
  static const _mono = TextStyle(
    fontFamily: DFonts.mono,
    fontFamilyFallback: [DFonts.sans], // Arabic letters inside figures and dates
    color: DColors.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static final figureXL = _mono.copyWith(fontSize: 34, height: 1.05, fontWeight: FontWeight.w500, letterSpacing: -0.5);
  static final figure = _mono.copyWith(fontSize: 22, height: 1.1, fontWeight: FontWeight.w500);
  static final figureSmall = _mono.copyWith(fontSize: 14, height: 1.3, fontWeight: FontWeight.w500);
  static final meta = _mono.copyWith(fontSize: 12, height: 1.3, color: DColors.textMuted);
}

/// Cheap page transition: fade + small rise, no blur or scale of the old page.
class _FadeRiseTransitions extends PageTransitionsBuilder {
  const _FadeRiseTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final a = CurvedAnimation(parent: animation, curve: DMotion.curve);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(a),
        child: child,
      ),
    );
  }
}

abstract final class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: DColors.accent,
      onPrimary: DColors.onAccent,
      secondary: DColors.accent,
      onSecondary: DColors.onAccent,
      surface: DColors.bg,
      onSurface: DColors.text,
      surfaceContainerLowest: DColors.deepest,
      surfaceContainerLow: DColors.card,
      surfaceContainer: DColors.card,
      surfaceContainerHigh: DColors.raised,
      surfaceContainerHighest: DColors.raised,
      onSurfaceVariant: DColors.textSecondary,
      outline: DColors.hairlineStrong,
      outlineVariant: DColors.hairline,
      error: DColors.negative,
      onError: Colors.white,
    );

    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(DRadius.control));
    const buttonText = TextStyle(fontFamily: DFonts.sans, fontSize: 15, fontWeight: FontWeight.w500);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: DFonts.sans,
      scaffoldBackgroundColor: DColors.bg,
      canvasColor: DColors.bg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: const Color(0x0AEDEDED),
      dividerColor: DColors.hairline,
      textTheme: TextTheme(
        displaySmall: DText.display,
        headlineSmall: DText.title,
        titleLarge: DText.heading,
        titleMedium: DText.bodyStrong,
        titleSmall: DText.label,
        bodyLarge: DText.body,
        bodyMedium: DText.secondary.copyWith(color: DColors.text),
        bodySmall: DText.caption,
        labelLarge: buttonText,
        labelMedium: DText.label,
        labelSmall: DText.meta,
      ),
      iconTheme: const IconThemeData(color: DColors.textSecondary, size: 20),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _FadeRiseTransitions(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: _FadeRiseTransitions(),
        TargetPlatform.macOS: _FadeRiseTransitions(),
        TargetPlatform.linux: _FadeRiseTransitions(),
        TargetPlatform.fuchsia: _FadeRiseTransitions(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: DColors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: DSpace.page,
        foregroundColor: DColors.text,
        iconTheme: const IconThemeData(color: DColors.text, size: 22),
        titleTextStyle: DText.heading,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DColors.accent,
          foregroundColor: DColors.onAccent,
          disabledBackgroundColor: DColors.raised,
          disabledForegroundColor: DColors.textMuted,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x5),
          shape: controlShape,
          textStyle: buttonText,
        ).copyWith(
          overlayColor: const WidgetStatePropertyAll(Color(0x14000000)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: DColors.raised,
          foregroundColor: DColors.text,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x5),
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: DColors.text,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x5),
          side: const BorderSide(color: DColors.hairlineStrong),
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: DColors.textSecondary,
          minimumSize: const Size(48, 40),
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x3),
          shape: controlShape,
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: DColors.textSecondary, minimumSize: const Size(40, 40)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DColors.card,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: 14),
        hintStyle: DText.secondary.copyWith(color: DColors.textMuted),
        labelStyle: DText.secondary,
        floatingLabelStyle: DText.label.copyWith(color: DColors.text),
        prefixIconColor: DColors.textMuted,
        suffixIconColor: DColors.textMuted,
        errorStyle: DText.caption.copyWith(color: DColors.negative),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          borderSide: const BorderSide(color: DColors.hairlineStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          borderSide: const BorderSide(color: DColors.hairlineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          borderSide: const BorderSide(color: DColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          borderSide: const BorderSide(color: DColors.negative),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          borderSide: const BorderSide(color: DColors.negative, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: DColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DRadius.card),
          side: const BorderSide(color: DColors.hairline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: DColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DRadius.panel),
          side: const BorderSide(color: DColors.hairline),
        ),
        titleTextStyle: DText.heading,
        contentTextStyle: DText.secondary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: DColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: DColors.hairlineStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(DRadius.panel))),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: DColors.raised,
        contentTextStyle: DText.body.copyWith(fontSize: 14),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          side: const BorderSide(color: DColors.hairlineStrong),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: DColors.deepest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: DColors.accentSoft,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DRadius.control)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => DText.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: s.contains(WidgetState.selected) ? DColors.text : DColors.textMuted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 22,
              color: s.contains(WidgetState.selected) ? DColors.accent : DColors.textMuted,
            )),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: DColors.deepest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: DColors.textSecondary,
        textColor: DColors.text,
        titleTextStyle: DText.body,
        subtitleTextStyle: DText.caption,
        contentPadding: const EdgeInsets.symmetric(horizontal: DSpace.x4),
        minVerticalPadding: DSpace.x3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DRadius.control)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: DColors.raised,
        selectedColor: DColors.accentSoft,
        side: const BorderSide(color: DColors.hairline),
        labelStyle: DText.label,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DRadius.tag + 2)),
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x2, vertical: DSpace.x1),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? DColors.accent : Colors.transparent),
        checkColor: const WidgetStatePropertyAll(DColors.onAccent),
        side: const BorderSide(color: DColors.textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? DColors.onAccent : DColors.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? DColors.accent : DColors.raised),
        trackOutlineColor: const WidgetStatePropertyAll(DColors.hairlineStrong),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: DColors.accent,
        linearTrackColor: DColors.raised,
        circularTrackColor: Colors.transparent,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: DText.body,
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(DColors.raised),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(DRadius.control))),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: DColors.raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        textStyle: DText.body,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DRadius.control),
          side: const BorderSide(color: DColors.hairlineStrong),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: DColors.text,
        unselectedLabelColor: DColors.textMuted,
        labelStyle: DText.bodyStrong.copyWith(fontSize: 14),
        unselectedLabelStyle: DText.body.copyWith(fontSize: 14),
        indicatorColor: DColors.accent,
        dividerColor: DColors.hairline,
        indicatorSize: TabBarIndicatorSize.label,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: DColors.raised, borderRadius: BorderRadius.circular(DRadius.tag)),
        textStyle: DText.caption.copyWith(color: DColors.text),
      ),
    );
  }
}
