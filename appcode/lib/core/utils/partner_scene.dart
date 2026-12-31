import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum PartnerScene { dawn, morning, afternoon, evening, night }

PartnerScene sceneForHour(int hour) {
  if (hour >= 5 && hour < 8) return PartnerScene.dawn;
  if (hour >= 8 && hour < 12) return PartnerScene.morning;
  if (hour >= 12 && hour < 17) return PartnerScene.afternoon;
  if (hour >= 17 && hour < 21) return PartnerScene.evening;
  return PartnerScene.night;
}

String sceneLabel(PartnerScene scene) => switch (scene) {
      PartnerScene.dawn => 'Dawn',
      PartnerScene.morning => 'Morning',
      PartnerScene.afternoon => 'Afternoon',
      PartnerScene.evening => 'Evening',
      PartnerScene.night => 'Night',
    };

/// The flat light printed behind a person at that hour.
Color sceneLight(PartnerScene scene) => switch (scene) {
      PartnerScene.dawn => AppColors.dawn,
      PartnerScene.morning => AppColors.morning,
      PartnerScene.afternoon => AppColors.afternoon,
      PartnerScene.evening => AppColors.evening,
      PartnerScene.night => AppColors.night,
    };

/// Text colour that reads on [sceneLight].
Color sceneInk(PartnerScene scene) => switch (scene) {
      PartnerScene.evening || PartnerScene.night => Colors.white,
      _ => AppColors.ink,
    };

/// The table dims after dark so the app is easy on the eyes in bed.
Color tableFor(PartnerScene mine) =>
    mine == PartnerScene.night ? AppColors.tableNight : AppColors.table;
