import 'package:flutter/material.dart';

import 'app_theme.dart';

abstract final class MeatTheme {
  static const primary = Color(0xFFA71930);
  static const pressed = Color(0xFF801226);
  static const sand = Color(0xFFF8F3ED);
  static const ink = Color(0xFF241C1C);
  static const soft = Color(0xFFFCECEF);
  static const canvas = Color(0xFFF8F3ED);
  static const muted = Color(0xFF756969);

  static Widget wrap(BuildContext context, Widget child) {
    final base = Theme.of(context);
    final nav = base.navigationBarTheme;
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          primary: primary,
          onPrimary: Colors.white,
          primaryContainer: soft,
          onPrimaryContainer: pressed,
          secondary: sand,
          onSecondary: ink,
          surface: Colors.white,
          onSurface: ink,
          onSurfaceVariant: muted,
          error: const Color(0xFFA71B14),
        ),
        textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: ink,
          titleTextStyle: base.textTheme.titleLarge?.copyWith(
            color: ink,
            fontFamily: AppTheme.fontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
        chipTheme: base.chipTheme.copyWith(
          labelStyle: base.textTheme.labelLarge?.copyWith(
            fontFamily: AppTheme.fontFamily,
            color: ink,
          ),
        ),
        navigationBarTheme: nav.copyWith(
          indicatorColor: soft,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final style =
                nav.labelTextStyle?.resolve(states) ??
                base.textTheme.labelSmall;
            return style?.copyWith(
              color: states.contains(WidgetState.selected) ? pressed : muted,
            );
          }),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: pressed),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: primary, width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style:
              FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).copyWith(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? null
                      : states.contains(WidgetState.pressed)
                      ? pressed
                      : primary,
                ),
              ),
        ),
      ),
      child: child,
    );
  }
}
