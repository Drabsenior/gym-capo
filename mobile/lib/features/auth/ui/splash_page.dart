import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: Brand.heroGradient),
        child: Center(child: Text('🏋️', style: TextStyle(fontSize: 72))),
      ),
    );
  }
}
