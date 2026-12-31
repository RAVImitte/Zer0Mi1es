import 'package:flutter/widgets.dart';

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 260);
  static const Duration flip = Duration(milliseconds: 620);
  static const Curve curve = Cubic(0.16, 1, 0.3, 1);

  /// Off in tests: the couple on Home never stops moving, so waiting for
  /// stillness would never end.
  static bool idle = true;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
