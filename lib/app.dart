import 'dart:async';

import 'package:flutter/material.dart';

import 'core/design.dart';
import 'screens/shell.dart';
import 'state/app_controller.dart';
import 'widgets/ui.dart';

class StudiqApp extends StatefulWidget {
  const StudiqApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<StudiqApp> createState() => _StudiqAppState();
}

class _StudiqAppState extends State<StudiqApp> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.initialize());
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AppScope(
      controller: c,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          return MaterialApp(
            title: 'STUDIQ',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: c.themeMode,
            builder: (context, child) =>
                _Chrome(child: child ?? const SizedBox.shrink()),
            home: c.initializing
                ? const _Splash()
                : c.error != null
                ? _ErrorView(message: c.error!, onRetry: c.initialize)
                : const MainShell(),
          );
        },
      ),
    );
  }
}

class _Chrome extends StatefulWidget {
  const _Chrome({required this.child});

  final Widget child;

  @override
  State<_Chrome> createState() => _ChromeState();
}

class _ChromeState extends State<_Chrome> {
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

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Backdrop(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('STUDIQ', style: context.text.displayMedium),
              const SizedBox(height: 16),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Could not start STUDIQ',
                message: message,
                actionLabel: 'Try again',
                onAction: () => unawaited(onRetry()),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
