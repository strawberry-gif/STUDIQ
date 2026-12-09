import 'dart:async';

import 'package:flutter/material.dart';

import 'core/design.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell/main_shell.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';
import 'widgets/app_scope.dart';
import 'widgets/atmosphere.dart';
import 'widgets/controls.dart';
import 'widgets/owl.dart';
import 'services/companion_engine.dart';

class StudiqApp extends StatefulWidget {
  const StudiqApp({super.key, required this.state});

  final AppState state;

  @override
  State<StudiqApp> createState() => _StudiqAppState();
}

class _StudiqAppState extends State<StudiqApp> {
  bool _splashElapsed = false;

  @override
  void initState() {
    super.initState();
    if (!widget.state.initialized) {
      unawaited(widget.state.initialize());
    }
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _splashElapsed = true);
    });
  }

  @override
  void dispose() {
    widget.state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          return MaterialApp(
            title: 'STUDIQ',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: widget.state.themeMode,
            builder: (context, child) =>
                _SystemChrome(child: child ?? const SizedBox.shrink()),
            home: _RootGate(state: widget.state, splashElapsed: _splashElapsed),
          );
        },
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate({required this.state, required this.splashElapsed});

  final AppState state;
  final bool splashElapsed;

  @override
  Widget build(BuildContext context) {
    final Widget screen;
    if (!splashElapsed || state.initializing) {
      screen = const SplashScreen(key: ValueKey('splash'));
    } else if (state.error != null) {
      screen = _ErrorScreen(
        key: const ValueKey('error'),
        message: state.error!,
        onRetry: state.retryInitialization,
      );
    } else if (!state.isOnboarded) {
      screen = const OnboardingScreen(key: ValueKey('onboarding'));
    } else {
      screen = const MainShell(key: ValueKey('shell'));
    }
    return AnimatedSwitcher(
      duration: AppMotion.slow,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: screen,
    );
  }
}

class _SystemChrome extends StatefulWidget {
  const _SystemChrome({required this.child});

  final Widget child;

  @override
  State<_SystemChrome> createState() => _SystemChromeState();
}

class _SystemChromeState extends State<_SystemChrome> {
  Brightness? _applied;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (brightness != _applied) {
      _applied = brightness;
      applySystemChrome(brightness);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({super.key, required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Atmosphere(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CompanionOwl(
                      mood: CompanionMood.thinking,
                      size: 140,
                      animate: true,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'A quiet hiccup',
                      textAlign: TextAlign.center,
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your data stays on this device. Nothing was uploaded or lost.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Try again',
                      icon: Icons.refresh_rounded,
                      onPressed: () => unawaited(onRetry()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
