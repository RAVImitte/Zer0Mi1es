import 'package:flutter/material.dart';

import '../core/widgets/logo.dart';
import '../core/widgets/table_page.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const TableSurface(child: OpeningHeart());
}

/// Shown until there is something whole to show.
class OpeningHeart extends StatelessWidget {
  const OpeningHeart({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: 'Opening Zero Miles',
      child: const LogoHeart(size: 132),
    ),
  );
}
