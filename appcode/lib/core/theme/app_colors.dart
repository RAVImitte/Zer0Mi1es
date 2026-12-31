import 'package:flutter/material.dart';

/// Strawberry milk by day, lavender at night. Outlines are plum, never black.
abstract final class AppColors {
  /// Behind every screen.
  static const Color table = Color(0xFFFFD6E3);
  static const Color tableNight = Color(0xFFD5CBFA);

  /// Cards, sheets and what is written on them.
  static const Color stock = Color(0xFFFFFBFD);
  static const Color stockShade = Color(0xFFF8E4ED);
  static const Color ink = Color(0xFF3B1B3F);
  static const Color inkSoft = Color(0xFF6B4870);

  /// Text straight on the background.
  static const Color onTable = ink;
  static const Color onTableSoft = Color(0xFF633F68);

  static const Color red = Color(0xFFD62B5B);
  static const Color blush = Color(0xFFFF8FB0);
  static const Color sun = Color(0xFFFFCB45);
  static const Color peach = Color(0xFFFF9F6B);
  static const Color sky = Color(0xFF5B9BEA);
  static const Color leaf = Color(0xFF1F7D55);
  static const Color mint = Color(0xFFBDE9CB);

  /// The sky behind each person, by their local hour.
  static const Color dawn = Color(0xFFFFD0BE);
  static const Color morning = Color(0xFFCBEBFF);
  static const Color afternoon = Color(0xFFABDDFF);
  static const Color evening = Color(0xFF7C57AB);
  static const Color night = Color(0xFF322F69);

  static const Color shadow = Color(0x2E3B1B3F);
}
