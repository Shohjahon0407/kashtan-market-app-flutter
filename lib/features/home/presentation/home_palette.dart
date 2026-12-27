import 'package:flutter/material.dart';

/// Colors for the Home directory and its navigation chrome only.
abstract final class HomePalette {
  static const canvas = Color(0xFFFFFFFF);
  static const card = Colors.white;
  static const outline = Color(0xFFDCE4DE);
  static const title = Color(0xFF17231F);
  static const subtitle = Color(0xFF40544B);
  static const accent = Color(0xFF007A59);
  static const household = Color(0xFFE0F6EF);
  static const marinade = Color(0xFFFFF0DE);
  static const meat = Color(0xFFFCEBEC);
  static const sage = Color(0xFFE1F7EF);
  static const muted = Color(0xFFF4F6F5);
  static const gold = Color(0xFFFFCC45);
  static const alert = Color(0xFFE53935);
  static const deepGreen = Color(0xFF006346);
  static const cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(18)),
    side: BorderSide(color: outline),
  );
}
