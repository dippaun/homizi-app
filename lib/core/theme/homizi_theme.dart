import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_motion.dart';

/// Material 3 theme. Component size, shape, elevation, and state layers come
/// from the Material defaults (`useMaterial3: true`). The seed is the logo
/// orange. Surfaces stay white. Labels on that orange stay near-black.
abstract final class HomiziTheme {
  static const fontFamily = 'PlusJakartaSans';

  /// Plus Jakarta Sans for headings, Inter for body and labels.
  ///
  /// Headings stay near-black and heavy. Body copy is a step softer. Captions
  /// use the muted grey that still clears 4.5:1 on white.
  static TextTheme _type(TextTheme base) {
    final headings = GoogleFonts.plusJakartaSansTextTheme(base);
    final reading = GoogleFonts.interTextTheme(headings);
    TextStyle? display(TextStyle? style) {
      return style?.copyWith(
        color: HomiziColors.ink,
        fontWeight: FontWeight.w800,
      );
    }

    TextStyle? title(TextStyle? style) {
      return style?.copyWith(
        color: HomiziColors.ink,
        fontWeight: FontWeight.w700,
      );
    }

    TextStyle? body(TextStyle? style, Color color) {
      return style?.copyWith(color: color);
    }

    return reading
        .copyWith(
          displayLarge: display(headings.displayLarge),
          displayMedium: display(headings.displayMedium),
          displaySmall: display(headings.displaySmall),
          headlineLarge: display(headings.headlineLarge),
          headlineMedium: display(headings.headlineMedium),
          headlineSmall: display(headings.headlineSmall),
          titleLarge: title(headings.titleLarge),
          titleMedium: title(headings.titleMedium),
          titleSmall: title(headings.titleSmall),
          bodyLarge: body(reading.bodyLarge, HomiziColors.ink),
          bodyMedium: body(reading.bodyMedium, HomiziColors.inkSoft),
          bodySmall: body(reading.bodySmall, HomiziColors.muted),
          labelLarge: body(reading.labelLarge, HomiziColors.ink),
          labelMedium: body(reading.labelMedium, HomiziColors.ink),
          labelSmall: body(reading.labelSmall, HomiziColors.muted),
        )
        .apply(
          // Plus Jakarta has no rupee sign. Roboto and the platform sans do.
          fontFamilyFallback: const ['Roboto', 'Noto Sans', 'sans-serif'],
        );
  }

  static const _radius = BorderRadius.all(Radius.circular(16));

  static final ButtonStyle _filled =
      FilledButton.styleFrom(
        backgroundColor: HomiziColors.primary,
        foregroundColor: HomiziColors.onPrimary,
        disabledBackgroundColor: HomiziColors.accentDisabled,
        disabledForegroundColor: HomiziColors.onPrimary,
        minimumSize: const Size(44, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: HomiziColors.onPrimary,
        ),
      ).copyWith(
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return HomiziColors.inkPressed;
          }
          if (states.contains(WidgetState.hovered)) {
            return HomiziColors.inkHover;
          }
          return null;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return const BorderSide(color: HomiziColors.ink, width: 3);
          }
          return BorderSide.none;
        }),
      );

  static final ButtonStyle _outlined =
      OutlinedButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        backgroundColor: HomiziColors.white,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: const BorderSide(color: HomiziColors.accent, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: _radius),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: HomiziColors.ink,
        ),
      ).copyWith(
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return HomiziColors.accentWash;
          }
          if (states.contains(WidgetState.hovered)) {
            return HomiziColors.accentWashHover;
          }
          return null;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return const BorderSide(color: HomiziColors.ink, width: 3);
          }
          return const BorderSide(color: HomiziColors.accent, width: 1.5);
        }),
      );

  static final ButtonStyle _text =
      TextButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ).copyWith(
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return const BorderSide(color: HomiziColors.ink, width: 3);
          }
          return BorderSide.none;
        }),
      );

  static final ButtonStyle _icon =
      IconButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        hoverColor: HomiziColors.accentWash,
        minimumSize: const Size(48, 48),
      ).copyWith(
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return const BorderSide(color: HomiziColors.ink, width: 3);
          }
          return BorderSide.none;
        }),
      );

  static ThemeData light() {
    final seeded = ColorScheme.fromSeed(
      seedColor: HomiziColors.accent,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final scheme = seeded.copyWith(
      primary: HomiziColors.accent,
      onPrimary: HomiziColors.ink,
      primaryContainer: HomiziColors.accentWash,
      onPrimaryContainer: HomiziColors.ink,
      secondaryContainer: HomiziColors.accentWash,
      onSecondaryContainer: HomiziColors.ink,
      outline: HomiziColors.line,
      outlineVariant: HomiziColors.line,
      surface: HomiziColors.white,
      onSurface: HomiziColors.ink,
      onSurfaceVariant: HomiziColors.muted,
      surfaceTint: HomiziColors.white,
      surfaceContainerLowest: HomiziColors.white,
      surfaceContainerLow: HomiziColors.white,
      surfaceContainer: HomiziColors.white,
      surfaceContainerHigh: HomiziColors.white,
      surfaceContainerHighest: HomiziColors.mist,
      inverseSurface: HomiziColors.ink,
      onInverseSurface: HomiziColors.white,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: HomiziColors.soft,
      canvasColor: HomiziColors.white,
      // The off track used surfaceContainerHighest (= soft), the same colour
      // as the page, and had no outline, so an off switch was invisible.
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? HomiziColors.logoOrange
              : HomiziColors.white,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? HomiziColors.logoOrange
              : HomiziColors.muted,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? HomiziColors.white
              : HomiziColors.muted,
        ),
      ),
    );
    final text = _type(base.textTheme);
    return base.copyWith(
      focusColor: HomiziColors.accentWash,
      textTheme: text,
      primaryTextTheme: _type(base.primaryTextTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: HomiziColors.soft,
        foregroundColor: HomiziColors.ink,
        surfaceTintColor: HomiziColors.soft,
        elevation: 0,
        scrolledUnderElevation: 3,
        centerTitle: false,
        toolbarHeight: 64,
        titleTextStyle: text.titleLarge?.copyWith(color: HomiziColors.ink),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: HomiziColors.white,
        surfaceTintColor: HomiziColors.white,
        indicatorColor: HomiziColors.accentWash,
        height: 80,
        elevation: 3,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: HomiziColors.white,
        surfaceTintColor: HomiziColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(26)),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: HomiziColors.ink,
        ),
        contentTextStyle: TextStyle(
          fontSize: 14.5,
          height: 1.4,
          color: HomiziColors.muted,
        ),
        actionsPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
      ),
      // Toasts (Toasts.dc.html): a light card, ink words, orange action, no
      // border. showHomiziToast is the one toast; this only styles a stray
      // SnackBar the same way.
      snackBarTheme: homiziSnackBarTheme,
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: HomiziColors.accent,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: HomiziColors.accent,
        foregroundColor: HomiziColors.onPrimary,
      ),
      // Press shows a highlight colour change, no ripple (HomiziMotion).
      splashFactory: NoSplash.splashFactory,
      hoverColor: HomiziColors.accentHover,
      cardTheme: const CardThemeData(
        color: HomiziColors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: HomiziColors.glassShadowSoft,
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(22)),
          side: BorderSide(color: HomiziColors.hairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: _filled),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _outlined),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _filled),
      textButtonTheme: TextButtonThemeData(style: _text),
      iconButtonTheme: IconButtonThemeData(style: _icon),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: HomiziColors.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: TextStyle(
          fontFamily: 'Inter',
          color: HomiziColors.muted,
          fontSize: 14,
        ),
        labelStyle: TextStyle(
          fontFamily: 'Inter',
          color: HomiziColors.ink,
          fontWeight: FontWeight.w600,
        ),
        floatingLabelStyle: TextStyle(
          fontFamily: 'Inter',
          color: HomiziColors.ink,
          fontWeight: FontWeight.w700,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: HomiziColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: HomiziColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: HomiziColors.accent, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: HomiziColors.white,
        selectedColor: HomiziColors.primary,
        disabledColor: HomiziColors.field,
        checkmarkColor: HomiziColors.onPrimary,
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Inter',
            color: states.contains(WidgetState.selected)
                ? HomiziColors.onPrimary
                : HomiziColors.ink,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: 'Inter',
          color: HomiziColors.onPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? HomiziColors.primary
                : HomiziColors.hairline,
          ),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: HomiziColors.ink,
        textColor: HomiziColors.ink,
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
      dividerTheme: const DividerThemeData(
        color: HomiziColors.line,
        space: 16,
        thickness: 1,
      ),
      dropdownMenuTheme: _dropdownMenu,
      menuTheme: _menu,
      menuButtonTheme: _menuButton,
      popupMenuTheme: _popupMenu,
      pageTransitionsTheme: _transitions,
    );
  }

  /// Contrast-safe dark scheme. The app still boots in [light].
  static ThemeData dark() {
    final seeded = ColorScheme.fromSeed(
      seedColor: HomiziColors.accent,
      brightness: Brightness.dark,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final scheme = seeded.copyWith(
      primary: HomiziColors.accent,
      onPrimary: HomiziColors.ink,
      primaryContainer: HomiziColors.nightAccentContainer,
      onPrimaryContainer: HomiziColors.accentWash,
      secondaryContainer: HomiziColors.nightAccentContainer,
      onSecondaryContainer: HomiziColors.accentWash,
      surface: HomiziColors.night,
      onSurface: HomiziColors.nightInk,
      onSurfaceVariant: HomiziColors.nightMuted,
      outline: HomiziColors.nightLine,
      outlineVariant: HomiziColors.nightLine,
      surfaceTint: HomiziColors.night,
      surfaceContainerLowest: HomiziColors.night,
      surfaceContainerLow: HomiziColors.nightRaised,
      surfaceContainer: HomiziColors.nightRaised,
      surfaceContainerHigh: HomiziColors.nightHigh,
      surfaceContainerHighest: HomiziColors.nightHighest,
      inverseSurface: HomiziColors.white,
      onInverseSurface: HomiziColors.ink,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: HomiziColors.night,
      canvasColor: HomiziColors.night,
    );
    final text = base.textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: HomiziColors.nightInk,
      displayColor: HomiziColors.nightInk,
    );
    return base.copyWith(
      focusColor: HomiziColors.accentWash,
      textTheme: text,
      primaryTextTheme: base.primaryTextTheme.apply(
        fontFamily: fontFamily,
        bodyColor: HomiziColors.ink,
        displayColor: HomiziColors.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: HomiziColors.night,
        foregroundColor: HomiziColors.nightInk,
        surfaceTintColor: HomiziColors.night,
        elevation: 0,
        scrolledUnderElevation: 3,
        centerTitle: false,
        toolbarHeight: 64,
        titleTextStyle: text.titleLarge?.copyWith(color: HomiziColors.nightInk),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: HomiziColors.night,
        surfaceTintColor: HomiziColors.night,
        indicatorColor: HomiziColors.nightAccentContainer,
        height: 80,
        elevation: 3,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: HomiziColors.nightRaised,
      ),
      snackBarTheme: homiziSnackBarTheme,
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: HomiziColors.accent,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: HomiziColors.accent,
        foregroundColor: HomiziColors.onPrimary,
      ),
      // Press shows a highlight colour change, no ripple (HomiziMotion).
      splashFactory: NoSplash.splashFactory,
      cardTheme: const CardThemeData(
        color: HomiziColors.nightRaised,
        surfaceTintColor: Colors.transparent,
        shadowColor: HomiziColors.shadowNight,
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: _filled),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _outlined),
      dividerTheme: const DividerThemeData(
        color: HomiziColors.nightLine,
        space: 16,
        thickness: 1,
      ),
      dropdownMenuTheme: _dropdownMenu,
      menuTheme: _menu,
      menuButtonTheme: _menuButton,
      popupMenuTheme: _popupMenu,
      pageTransitionsTheme: _transitions,
    );
  }
}

/// Menus stay a white surface with ink type. The selected row is a pale
/// orange wash. A solid navy focus colour used to paint the dropdown header
/// and hide the items.
const _menuShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
);

const _menuStyle = MenuStyle(
  backgroundColor: WidgetStatePropertyAll(HomiziColors.white),
  surfaceTintColor: WidgetStatePropertyAll(HomiziColors.clear),
  elevation: WidgetStatePropertyAll(6),
  shape: WidgetStatePropertyAll(_menuShape),
);

const _menuLabel = TextStyle(
  color: HomiziColors.ink,
  fontSize: 16,
  fontFamily: 'Inter',
);

const _dropdownMenu = DropdownMenuThemeData(
  textStyle: _menuLabel,
  menuStyle: _menuStyle,
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: HomiziColors.white,
  ),
);

const _menu = MenuThemeData(style: _menuStyle);

final MenuButtonThemeData _menuButton = MenuButtonThemeData(
  style: ButtonStyle(
    foregroundColor: const WidgetStatePropertyAll(HomiziColors.ink),
    iconColor: const WidgetStatePropertyAll(HomiziColors.ink),
    overlayColor: const WidgetStatePropertyAll(HomiziColors.accentWash),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected) ||
          states.contains(WidgetState.focused)) {
        return HomiziColors.accentWash;
      }
      return HomiziColors.white;
    }),
    textStyle: const WidgetStatePropertyAll(_menuLabel),
    shape: const WidgetStatePropertyAll(_menuShape),
  ),
);

const PopupMenuThemeData _popupMenu = PopupMenuThemeData(
  color: HomiziColors.white,
  surfaceTintColor: HomiziColors.clear,
  textStyle: _menuLabel,
  labelTextStyle: WidgetStatePropertyAll(
    TextStyle(color: HomiziColors.ink, fontSize: 16, fontFamily: 'Inter'),
  ),
  shape: _menuShape,
);

const _transitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: HomiziPageTransitionsBuilder(),
    TargetPlatform.fuchsia: HomiziPageTransitionsBuilder(),
    TargetPlatform.iOS: HomiziPageTransitionsBuilder(),
    TargetPlatform.linux: HomiziPageTransitionsBuilder(),
    TargetPlatform.macOS: HomiziPageTransitionsBuilder(),
    TargetPlatform.windows: HomiziPageTransitionsBuilder(),
  },
);

/// Smooth shared-axis move. Reduced motion shows the page immediately.
///
/// The zoom builder is the fallback when motion is allowed so route timing
/// stays the same as the rest of the app's tests.
class HomiziPageTransitionsBuilder extends PageTransitionsBuilder {
  const HomiziPageTransitionsBuilder();

  @override
  Duration get transitionDuration => HomiziMotion.page;

  @override
  Duration get reverseTransitionDuration => HomiziMotion.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildHomiziTransition(context, animation, secondaryAnimation, child);
  }
}

/// Slide 8% and fade over the page underneath.
Widget buildHomiziTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return FadeTransition(opacity: animation, child: child);
  }
  final incoming = CurvedAnimation(
    parent: animation,
    curve: HomiziMotion.ease,
    reverseCurve: HomiziMotion.ease,
  );
  final outgoing = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeInOutCubic,
  );
  return SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(0.08, 0),
      end: Offset.zero,
    ).animate(incoming),
    child: FadeTransition(
      opacity: incoming,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.04, 0),
        ).animate(outgoing),
        child: child,
      ),
    ),
  );
}

/// The light toast look for any Material SnackBar.
const homiziSnackBarTheme = SnackBarThemeData(
  behavior: SnackBarBehavior.floating,
  backgroundColor: HomiziColors.white,
  contentTextStyle: TextStyle(
    color: HomiziColors.ink,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.35,
  ),
  actionTextColor: HomiziColors.accent,
  closeIconColor: HomiziColors.ink,
  elevation: 8,
  insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(20)),
  ),
);
