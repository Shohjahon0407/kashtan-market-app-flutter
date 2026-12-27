import 'package:flutter/material.dart';

/// Local to the household storefront. Shared order widgets opt in by ancestry.
class XozmakTheme extends InheritedWidget {
  const XozmakTheme._({required super.child});

  static const primary = Color(0xFF00736B);
  static const ink = Color(0xFF00554E);
  static const soft = Color(0xFFE0F6EF);
  static const canvas = Color(0xFFF4F8F7);
  static const deal = Color(0xFFB53620);
  static const sun = Color(0xFFFFCB55);

  static const text = Color(0xFF17231F);
  static const secondaryText = Color(0xFF455B55);
  static const shelfColors = [
    [soft, Color(0xFFF3FCF8)],
    [Color(0xFFDFF3FB), Color(0xFFF2FAFF)],
    [Color(0xFFFFEAB8), Color(0xFFFFF8E8)],
  ];
  static const showcaseColors = [
    primary,
    Color(0xFF15576A),
    Color(0xFF93461C),
    ink,
    Color(0xFF116350),
  ];

  static bool active(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<XozmakTheme>() != null;

  static Color accent(BuildContext context) =>
      active(context) ? primary : Theme.of(context).colorScheme.primary;

  static Widget wrap(BuildContext context, Widget child) {
    final base = Theme.of(context);
    final nav = base.navigationBarTheme;
    return XozmakTheme._(
      child: Theme(
        data: base.copyWith(
          colorScheme: base.colorScheme.copyWith(
            primary: primary,
            onSurface: text,
            onSurfaceVariant: secondaryText,
            surface: Colors.white,
            onPrimary: Colors.white,
            primaryContainer: soft,
            onPrimaryContainer: ink,
          ),
          scaffoldBackgroundColor: canvas,
          appBarTheme: base.appBarTheme.copyWith(
            backgroundColor: Colors.white,
            titleTextStyle: base.textTheme.titleLarge,
          ),
          listTileTheme: base.listTileTheme.copyWith(
            titleTextStyle: base.textTheme.titleMedium,
            subtitleTextStyle: base.textTheme.bodySmall,
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              textStyle: base.textTheme.labelLarge,
            ).merge(base.outlinedButtonTheme.style),
          ),
          navigationBarTheme: nav.copyWith(
            indicatorColor: soft,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final style =
                  nav.labelTextStyle?.resolve(states) ??
                  base.textTheme.labelSmall;
              return states.contains(WidgetState.selected)
                  ? style?.copyWith(color: ink)
                  : style;
            }),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).merge(base.filledButtonTheme.style),
          ),
        ),
        child: child,
      ),
    );
  }

  @override
  bool updateShouldNotify(XozmakTheme oldWidget) => false;
}
