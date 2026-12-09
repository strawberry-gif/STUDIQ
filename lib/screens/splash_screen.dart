import 'package:flutter/material.dart';

import '../core/design.dart';
import '../widgets/atmosphere.dart';
import '../widgets/owl.dart';
import '../services/companion_engine.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final logo = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.6, curve: Curves.easeOutBack),
    );
    final words = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    );
    return Scaffold(
      body: Atmosphere(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                const Spacer(flex: 2),
                FadeTransition(
                  opacity: logo,
                  child: ScaleTransition(
                    scale: Tween(begin: 0.72, end: 1.0).animate(logo),
                    child: Column(
                      children: [
                        const AppLogo(size: 76),
                        const SizedBox(height: 20),
                        Text(
                          'STUDIQ',
                          style: context.text.displayMedium?.copyWith(
                            letterSpacing: 7,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: 44,
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [palette.accent, palette.accentDeep],
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                FadeTransition(
                  opacity: words,
                  child: Column(
                    children: [
                      CompanionOwl(
                        mood: CompanionMood.greeting,
                        size: 160,
                        animate: true,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Your academic life,\norganized.',
                        textAlign: TextAlign.center,
                        style: context.text.headlineLarge?.copyWith(
                          height: 1.22,
                          color: palette.ink.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                FadeTransition(
                  opacity: words,
                  child: Column(
                    children: [
                      SizedBox(
                        width: 42,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            backgroundColor: palette.border,
                            color: palette.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Offline-first. Private by design.',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
