import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('text is readable on every surface it is printed on', () {
    final pairs = {
      'ink on stock': (AppColors.ink, AppColors.stock),
      'soft ink on stock': (AppColors.inkSoft, AppColors.stock),
      'soft ink on shaded stock': (AppColors.inkSoft, AppColors.stockShade),
      'red on stock': (AppColors.red, AppColors.stock),
      'green on stock': (AppColors.leaf, AppColors.stock),
      'white on red': (Colors.white, AppColors.red),
      'ink on yellow': (AppColors.ink, AppColors.sun),
      'table text': (AppColors.onTable, AppColors.table),
      'soft table text': (AppColors.onTableSoft, AppColors.table),
      'night table text': (AppColors.onTableSoft, AppColors.tableNight),
      for (final scene in PartnerScene.values)
        '${scene.name} corner': (sceneInk(scene), sceneLight(scene)),
    };
    for (final MapEntry(key: name, value: (text, surface)) in pairs.entries) {
      expect(contrast(text, surface), greaterThanOrEqualTo(4.5), reason: name);
    }
  });
}
