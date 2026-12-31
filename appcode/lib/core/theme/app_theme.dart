import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_radii.dart';

abstract final class AppTheme {
  static const String fontFamily = 'Gabarito';

  static const SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  static TextStyle _t(double size, FontWeight weight,
          {double height = 1.35, double spacing = 0, Color? color}) =>
      TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        color: color ?? AppColors.ink,
      );

  static final TextTheme textTheme = TextTheme(
    displaySmall: _t(40, FontWeight.w900, height: 1.02, spacing: -0.8),
    headlineMedium: _t(28, FontWeight.w900, height: 1.08, spacing: -0.4),
    titleLarge: _t(22, FontWeight.w900, height: 1.12, spacing: -0.2),
    titleMedium: _t(18, FontWeight.w700, height: 1.2),
    bodyLarge: _t(18, FontWeight.w500),
    bodyMedium: _t(16, FontWeight.w500),
    labelLarge: _t(18, FontWeight.w900, height: 1.1),
    labelMedium: _t(15, FontWeight.w700, height: 1.2),
    labelSmall: _t(13, FontWeight.w700, height: 1.2),
  );

  static ThemeData get theme {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppColors.table,
      canvasColor: AppColors.stock,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.light(
        primary: AppColors.red,
        onPrimary: Colors.white,
        secondary: AppColors.sun,
        onSecondary: AppColors.ink,
        surface: AppColors.stock,
        onSurface: AppColors.ink,
        onSurfaceVariant: AppColors.inkSoft,
        error: AppColors.red,
        onError: Colors.white,
        outline: AppColors.inkSoft,
        outlineVariant: AppColors.stockShade,
      ),
      textTheme: textTheme,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.red,
        selectionColor: Color(0x55FF8FB0),
        selectionHandleColor: AppColors.red,
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.red),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
        hintStyle: textTheme.bodyLarge?.copyWith(color: AppColors.inkSoft),
        errorStyle: textTheme.labelSmall?.copyWith(color: AppColors.red),
        errorMaxLines: 2,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: border(AppColors.inkSoft, 1.5),
        enabledBorder: border(AppColors.inkSoft, 1.5),
        focusedBorder: border(AppColors.ink, 2.5),
        errorBorder: border(AppColors.red, 1.5),
        focusedErrorBorder: border(AppColors.red, 2.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle:
            textTheme.labelMedium?.copyWith(color: Colors.white),
        actionTextColor: AppColors.sun,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.stock,
        headerBackgroundColor: AppColors.red,
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.sheet),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
