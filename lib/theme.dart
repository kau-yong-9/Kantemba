import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Design tokens — "Market green and gold" (blueprint section 7).
///
/// Light theme. Money in is always [moneyIn] (green), money out always
/// [moneyOut] (red), everywhere in the app.
class KColors {
  // Header band (top of Home and every screen's app bar).
  static const header = Color(0xFF0E5A3A);
  static const headerText = Color(0xFFF4FBF6);
  static const headerMuted = Color(0xFFA9D8BE);

  // The one primary action on a screen (big gold button).
  static const gold = Color(0xFFF2B705);
  static const onGold = Color(0xFF2B2100);

  // Surfaces.
  static const background = Color(0xFFF5F8F2);
  static const tile = Color(0xFFE3EFDF);
  static const surface = Color(0xFFFFFFFF); // lists, sheets, input fields
  static const hairline = Color(0xFFD6E4D2);

  // Text and icons.
  static const ink = Color(0xFF13261C);
  static const muted = Color(0xFF5C7366);
  static const icon = Color(0xFF0E7A4C);

  // Money semantics.
  static const moneyIn = Color(0xFF2F7D3A);
  static const moneyOut = Color(0xFFC0392B);

  // ---- Legacy names -------------------------------------------------------
  // The old dark-theme screens still use these until each one is replaced
  // in the redesign steps. They now point at the new light palette so those
  // screens stay readable in the meantime. Do not use them in new code.
  static const bg = background;
  static const card = surface;
  static const rowAlt = background;
  static const green = moneyIn;
  static const greenBright = icon;
  static const red = moneyOut;
  static const blue = Color(0xFF2A6BB0);
  static const textPrimary = ink;
  static const textSecondary = muted;
}

/// The app's only font family, bundled from assets/fonts (works offline).
const kFontFamily = 'BricolageGrotesque';

/// Tabular figures so amounts line up in lists.
const kTabular = [FontFeature.tabularFigures()];

/// Ready-made text styles for the redesign's big, plain screens.
class KText {
  /// Huge figure, e.g. "Give change K300".
  static const hero = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 40,
    height: 1.1,
    fontWeight: FontWeight.w800,
    color: KColors.ink,
    fontFeatures: kTabular,
  );

  /// Screen question, e.g. "How did they pay?".
  static const title = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w800,
    color: KColors.ink,
  );

  /// Label on a big task tile or button.
  static const tile = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 18,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: KColors.ink,
  );

  static const body = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: KColors.ink,
  );

  /// Secondary line ("since 3 Dec"). Use on background/surface, not on
  /// tiles — muted on a tile is below 4.5:1, so use ink there instead.
  static const hint = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: KColors.muted,
  );

  /// An amount in a list row. Pass a colour for money in/out.
  /// 20sp bold counts as "large text" (needs 3:1), so green/red amounts
  /// stay readable even on a tile (4.3:1). Don't go below 19sp on tiles.
  static TextStyle money({double size = 20, Color color = KColors.ink}) => TextStyle(
        fontFamily: kFontFamily,
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        fontFeatures: kTabular,
      );
}

ThemeData buildKantembaTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: KColors.header,
    onPrimary: KColors.headerText,
    secondary: KColors.gold,
    onSecondary: KColors.onGold,
    tertiary: KColors.icon,
    onTertiary: Colors.white,
    error: KColors.moneyOut,
    onError: Colors.white,
    surface: KColors.surface,
    onSurface: KColors.ink,
    onSurfaceVariant: KColors.muted,
    surfaceContainerHighest: KColors.tile,
    outline: KColors.muted,
    outlineVariant: KColors.hairline,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: kFontFamily,
    scaffoldBackgroundColor: KColors.background,
    // Bigger default tap targets — users are not tech-savvy, often in a rush.
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
  );

  final text = base.textTheme
      .apply(bodyColor: KColors.ink, displayColor: KColors.ink, fontFamily: kFontFamily)
      .copyWith(
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
        bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 14, color: KColors.muted),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      );
  // Tabular figures everywhere so every amount lines up.
  TextStyle? tab(TextStyle? s) => s?.copyWith(fontFeatures: kTabular);
  final textTheme = text.copyWith(
    displayLarge: tab(text.displayLarge),
    displayMedium: tab(text.displayMedium),
    displaySmall: tab(text.displaySmall),
    headlineLarge: tab(text.headlineLarge),
    headlineMedium: tab(text.headlineMedium),
    headlineSmall: tab(text.headlineSmall),
    titleLarge: tab(text.titleLarge),
    titleMedium: tab(text.titleMedium),
    titleSmall: tab(text.titleSmall),
    bodyLarge: tab(text.bodyLarge),
    bodyMedium: tab(text.bodyMedium),
    bodySmall: tab(text.bodySmall),
    labelLarge: tab(text.labelLarge),
    labelMedium: tab(text.labelMedium),
    labelSmall: tab(text.labelSmall),
  );

  const bigButtonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)));
  const bigButtonSize = Size(64, 56);
  const buttonText = TextStyle(fontFamily: kFontFamily, fontSize: 18, fontWeight: FontWeight.w800);

  return base.copyWith(
    textTheme: textTheme,
    primaryColor: KColors.header,
    iconTheme: const IconThemeData(color: KColors.icon, size: 26),
    appBarTheme: const AppBarTheme(
      backgroundColor: KColors.header,
      foregroundColor: KColors.headerText,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      elevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: KColors.headerText, size: 26),
      actionsIconTheme: IconThemeData(color: KColors.headerText, size: 26),
      titleTextStyle: TextStyle(
        fontFamily: kFontFamily,
        color: KColors.headerText,
        fontWeight: FontWeight.w800,
        fontSize: 20,
      ),
    ),
    // One gold primary button per screen.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: KColors.gold,
        foregroundColor: KColors.onGold,
        disabledBackgroundColor: KColors.hairline,
        disabledForegroundColor: KColors.muted,
        elevation: 0,
        minimumSize: bigButtonSize,
        shape: bigButtonShape,
        textStyle: buttonText,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KColors.gold,
        foregroundColor: KColors.onGold,
        disabledBackgroundColor: KColors.hairline,
        disabledForegroundColor: KColors.muted,
        minimumSize: bigButtonSize,
        shape: bigButtonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KColors.header,
        side: const BorderSide(color: KColors.icon, width: 1.5),
        minimumSize: bigButtonSize,
        shape: bigButtonShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KColors.icon,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: kFontFamily, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: KColors.gold,
      foregroundColor: KColors.onGold,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: KColors.surface,
      selectedItemColor: KColors.header,
      unselectedItemColor: KColors.muted,
      type: BottomNavigationBarType.fixed,
    ),
    cardTheme: const CardThemeData(
      color: KColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: KColors.hairline),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: KColors.icon,
      textColor: KColors.ink,
      minVerticalPadding: 12,
    ),
    dividerTheme: const DividerThemeData(color: KColors.hairline, thickness: 1, space: 1),
    dividerColor: KColors.hairline,
    chipTheme: ChipThemeData(
      backgroundColor: KColors.surface,
      selectedColor: KColors.header,
      side: const BorderSide(color: KColors.hairline),
      labelStyle: const TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w700, color: KColors.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w700, color: KColors.headerText),
      checkmarkColor: KColors.headerText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: KColors.hairline,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: KColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: KColors.ink,
      contentTextStyle: TextStyle(fontFamily: kFontFamily, fontSize: 16, color: KColors.headerText),
      actionTextColor: KColors.gold,
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: KColors.icon),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? KColors.headerText : KColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? KColors.icon : KColors.hairline),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: KColors.icon,
      selectionHandleColor: KColors.icon,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KColors.surface,
      hintStyle: const TextStyle(fontFamily: kFontFamily, color: KColors.muted),
      labelStyle: const TextStyle(fontFamily: kFontFamily, color: KColors.muted),
      prefixIconColor: KColors.icon,
      suffixIconColor: KColors.icon,
      // Field edges use muted (4.8:1) so the box is visible, not the faint hairline.
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KColors.muted),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KColors.icon, width: 2),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: KColors.muted),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
  );
}

/// K + tabular-figure money formatting used everywhere in the app.
/// Whole amounts show as "K1,250"; amounts with ngwee as "K2.50".
String fmtZMW(num n) {
  final cents = (n * 100).round();
  final neg = cents < 0;
  final abs = cents.abs();
  final whole = (abs ~/ 100).toString();
  final ngwee = abs % 100;
  final buf = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  final frac = ngwee == 0 ? '' : '.${ngwee.toString().padLeft(2, '0')}';
  return '${neg ? '-' : ''}K$buf$frac';
}

/// A clock time like "14:05".
String fmtTime(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// An amount for an input box, without "K" or commas: 12 → "12", 9.5 → "9.50".
String plainAmount(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// A day in plain words: "today", "yesterday", "12 Dec", or "12 Dec 2025"
/// when it isn't this year. Lower-case so it reads well after "since".
String fmtDay(DateTime d) {
  final now = DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'today';
  if (diff == 1) return 'yesterday';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final s = '${d.day} ${months[d.month - 1]}';
  return d.year == now.year ? s : '$s ${d.year}';
}
