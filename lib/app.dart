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
                : c.isOnboarded
                ? const MainShell()
                : _WelcomeFlow(controller: c),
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
    final p = context.palette;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 190,
                  height: 190,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .32),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .7),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.primary.withValues(alpha: .12),
                        blurRadius: 34,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/images/studiq_owl.webp',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 12),
                Text('STUDIQ', style: context.text.displayMedium),
                const SizedBox(height: 8),
                Text(
                  'Learn smarter, one step at a time',
                  style: context.text.bodyMedium?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: p.accent,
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

class _WelcomeFlow extends StatefulWidget {
  const _WelcomeFlow({required this.controller});
  final AppController controller;

  @override
  State<_WelcomeFlow> createState() => _WelcomeFlowState();
}

class _WelcomeFlowState extends State<_WelcomeFlow> {
  final PageController _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_index < 2) {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      await widget.controller.completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final slides = const [
      _WelcomeSlide(
        title: 'Meet your study buddy!',
        description: 'Your little owl is here to help you stay curious, organized, and ready to learn.',
        icon: Icons.auto_awesome_rounded,
      ),
      _WelcomeSlide(
        title: 'Turn notes into practice',
        description: 'Bring your study files and make flashcards, multiple-choice, true or false, and identification activities.',
        icon: Icons.menu_book_rounded,
      ),
      _WelcomeSlide(
        title: 'Build better study habits',
        description: 'Stay focused with the study timer and keep track of your grades with the GWA tracker.',
        icon: Icons.track_changes_rounded,
      ),
    ];
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .48),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .7),
                        ),
                      ),
                      child: Icon(Icons.auto_stories_rounded, color: p.primary),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'STUDIQ',
                      style: context.text.titleLarge?.copyWith(
                        letterSpacing: 1.1,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => widget.controller.completeOnboarding(),
                      child: Text('Skip', style: TextStyle(color: p.muted)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => Column(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 280,
                                height: 280,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: .30),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .6),
                                  ),
                                ),
                              ),
                              if (i == 0)
                                Image.asset(
                                  'assets/images/studiq_owl.webp',
                                  fit: BoxFit.contain,
                                  width: 310,
                                )
                              else
                                Container(
                                  width: 220,
                                  height: 220,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .35),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: .75,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    slides[i].icon,
                                    size: 104,
                                    color: p.accent,
                                  ),
                                ),
                              Positioned(
                                right: 28,
                                top: 42,
                                child: Icon(
                                  Icons.auto_awesome,
                                  color: Colors.white.withValues(alpha: .95),
                                  size: 28,
                                ),
                              ),
                              Positioned(
                                left: 24,
                                bottom: 42,
                                child: Icon(
                                  Icons.star_rounded,
                                  color: p.accent.withValues(alpha: .65),
                                  size: 30,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                slides[i].title,
                                textAlign: TextAlign.center,
                                style: context.text.headlineLarge,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                slides[i].description,
                                textAlign: TextAlign.center,
                                style: context.text.bodyLarge?.copyWith(
                                  color: p.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    3,
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? p.primary
                            : Colors.white.withValues(alpha: .8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: _continue,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      _index == 2 ? 'Start studying' : 'Continue',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'No account needed • Works offline',
                  style: context.text.bodySmall?.copyWith(color: p.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeSlide {
  const _WelcomeSlide({
    required this.title,
    required this.description,
    required this.icon,
  });
  final String title;
  final String description;
  final IconData icon;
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
