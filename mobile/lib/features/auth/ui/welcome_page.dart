import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: Brand.heroGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Server status',
                    color: Colors.white70,
                    icon: const Icon(Icons.dns_outlined),
                    onPressed: () => context.push(Routes.status),
                  ),
                ),
                const Spacer(),
                const Center(child: _Hero()),
                const SizedBox(height: 36),
                Text(
                  'Gym Capo',
                  style: text.displaySmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  'The coach that never skips leg day.',
                  style: text.headlineSmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  'Tell us a little about you and get training that fits your '
                  'life. Zero judgement. Some puns.',
                  style: text.bodyLarge?.copyWith(color: Colors.white70),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.lime,
                    foregroundColor: Brand.ink,
                  ),
                  onPressed: () => context.go(Routes.register),
                  child: const Text("Let's get started"),
                ),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => context.go(Routes.login),
                  child: const Text('I already have an account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A big lime badge with little emoji bubbles that pop in once.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    const bubbles = [
      ('🔥', Alignment(-1, -0.7)),
      ('🥗', Alignment(1, -0.9)),
      ('⏱️', Alignment(-0.9, 0.95)),
      ('💪', Alignment(1, 0.75)),
    ];

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: SizedBox.square(
        dimension: 220,
        child: Stack(
          children: [
            Center(
              child: Container(
                width: 170,
                height: 170,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Brand.lime,
                  shape: BoxShape.circle,
                ),
                child: const Text('🏋️', style: TextStyle(fontSize: 84)),
              ),
            ),
            for (final (emoji, at) in bubbles)
              Align(
                alignment: at,
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
