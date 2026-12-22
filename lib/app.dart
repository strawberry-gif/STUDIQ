import 'dart:async';
import 'dart:math' as math;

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
                ? const SplashScreen(loading: true)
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

/// Prototype splash: wordmark, owl, tagline and the "Get started" button.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.loading = false, this.onStart});

  final bool loading;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
            child: Column(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'STUDIQ',
                        style: TextStyle(
                          fontFamily: AppTheme.font,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: p.isDark ? Colors.white : const Color(0xFF3553A4),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: 252,
                        height: 252,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 236,
                              height: 236,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: p.isDark ? 0.10 : 0.85),
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                  stops: const [0.3, 0.72],
                                ),
                              ),
                            ),
                            Transform.rotate(
                              angle: -2 * math.pi / 180,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: appOwl(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Study offline.\nLook calm doing it.',
                        textAlign: TextAlign.center,
                        style: context.text.headlineLarge?.copyWith(
                          fontSize: 31,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Flashcards, quizzes and focus timers\nbuilt from your own reviewers.',
                        textAlign: TextAlign.center,
                        style: context.text.bodyLarge?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          height: 1.55,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onStart != null)
                  ClayButton(label: 'Get started', onTap: onStart),
                if (loading) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: p.accent,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  'No account needed · Everything stays on this device',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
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
  /// 0 splash, 1..3 onboarding, 4 setup
  int _step = 0;
  bool _busy = false;
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _go(int step) => setState(() => _step = step);

  Future<void> _finish({required bool skip}) async {
    if (_busy) return;
    _busy = true;
    final name = _name.text.trim();
    try {
      if (!skip && name.isNotEmpty) {
        await widget.controller.setUserName(name);
      }
      await widget.controller.completeOnboarding();
      if (mounted) {
        showMessage(
          mounted ? context : context,
          !skip && name.isNotEmpty ? 'Welcome, $name!' : 'Welcome to STUDIQ',
        );
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (_step) {
      0 => SplashScreen(onStart: () => _go(1)),
      1 => _OnboardingPage(
        step: 1,
        showSkip: true,
        art: const _ArtOne(),
        title: 'Turn any reviewer\ninto games',
        subtitle: 'Upload a PDF, DOCX or TXT and STUDIQ builds your study set.',
        buttonLabel: 'Next',
        onNext: () => _go(2),
        onSkip: () => _go(4),
      ),
      2 => _OnboardingPage(
        step: 2,
        art: const _ArtTwo(),
        title: 'Review only what\nyou’re about to forget',
        subtitle: '',
        dueLabel: '12 due today',
        buttonLabel: 'Next',
        onNext: () => _go(3),
      ),
      3 => _OnboardingPage(
        step: 3,
        art: const _ArtThree(),
        title: 'Your GWA,\nalready computed',
        subtitle: 'Weighted by units, with target-grade planning for the rest of the semester.',
        buttonLabel: 'Continue',
        onNext: () => _go(4),
      ),
      _ => _SetupPage(
        nameController: _name,
        busy: _busy,
        onReplay: () => _go(1),
        onStart: () => _finish(skip: false),
        onSkip: () => _finish(skip: true),
      ),
    };
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.06, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_step), child: page),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.step,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onNext,
    this.showSkip = false,
    this.onSkip,
    this.dueLabel,
  });

  final int step;
  final Widget art;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onNext;
  final bool showSkip;
  final VoidCallback? onSkip;
  final String? dueLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
      child: Column(
        children: [
          SizedBox(
            height: 34,
            child: Row(
              children: [
                const Spacer(),
                if (showSkip)
                  GestureDetector(
                    onTap: onSkip,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          fontFamily: AppTheme.font,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.isDark ? p.muted : const Color(0xFF3553A4),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          _StepProgress(value: step / 3),
          Expanded(flex: 6, child: art),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.headlineLarge?.copyWith(fontSize: 28, height: 1.2),
          ),
          if (dueLabel != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: p.isDark ? const Color(0xFF33415F) : const Color(0xFFFFF0CA),
                borderRadius: BorderRadius.circular(30),
                boxShadow: p.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0xFFE5BD62),
                          offset: Offset(0, 4),
                          blurRadius: 0,
                        ),
                      ],
              ),
              child: Text(
                dueLabel!,
                style: TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: p.isDark ? const Color(0xFFFFE2A6) : const Color(0xFF1B2444),
                ),
              ),
            ),
          ],
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: context.text.bodyLarge?.copyWith(
                fontSize: 15,
                height: 1.55,
                fontWeight: FontWeight.w500,
                color: p.isDark ? p.muted : const Color(0xFF4A5376),
              ),
            ),
          ],
          const Spacer(flex: 2),
          ClayButton(label: buttonLabel, onTap: onNext),
        ],
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 14,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.surfaceMuted.withValues(alpha: p.isDark ? 0.7 : 1),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: p.shadow.withValues(alpha: 0.2),
            offset: const Offset(2, 3),
            blurRadius: 5,
            spreadRadius: -1,
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: MediaQuery.of(context).size.width * value.clamp(0.0, 1.0),
          decoration: BoxDecoration(
            gradient: AppGradients.progress,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }
}

/// Small tilted clay card used in onboarding art.
class _ArtCard extends StatelessWidget {
  const _ArtCard({
    required this.width,
    required this.height,
    required this.gradient,
    this.angle = 0,
    this.child,
  });

  final double width;
  final double height;
  final Gradient gradient;
  final double angle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle * math.pi / 180,
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0x551B2444),
              offset: const Offset(5, 8),
              blurRadius: 12,
              spreadRadius: -2,
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.gradient});

  final IconData icon;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 72,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0x331B2444),
            offset: const Offset(8, 12),
            blurRadius: 14,
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 30),
    );
  }
}

class _ArtOne extends StatelessWidget {
  const _ArtOne();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        gradient: p.isDark
            ? AppGradients.cardDark
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE3F1FF), Color(0xFFD6ECEF)],
              ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: context.softShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          return Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                child: appOwl(width: w * 0.6, height: h * 0.82),
              ),
              Positioned(
                left: 4,
                top: h * 0.1,
                child: const _IconBadge(
                  icon: Icons.upload_file_rounded,
                  gradient: AppGradients.coral,
                ),
              ),
              Positioned(
                right: 2,
                top: h * 0.16,
                child: const _IconBadge(
                  icon: Icons.grid_view_rounded,
                  gradient: AppGradients.teal,
                ),
              ),
              Positioned(
                left: 6,
                bottom: h * 0.08,
                child: const _IconBadge(
                  icon: Icons.menu_book_rounded,
                  gradient: LinearGradient(
                    colors: [Color(0xFFB59CE8), Color(0xFF8B6FD0)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ArtTwo extends StatelessWidget {
  const _ArtTwo();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final w = constraints.maxWidth;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned(
              right: w * 0.04,
              top: 0,
              child: Transform.rotate(
                angle: 8 * math.pi / 180,
                child: appOwl(width: 150, height: h * 0.55),
              ),
            ),
            Positioned(
              left: w * 0.12,
              top: h * 0.26,
              bottom: h * 0.04,
              width: w * 0.68,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _ArtCard(
                      width: w * 0.68,
                      height: h * 0.7,
                      angle: 9,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFA990E4), Color(0xFF7A5FC0)],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: _ArtCard(
                      width: w * 0.68,
                      height: h * 0.7,
                      angle: -8,
                      gradient: AppGradients.teal,
                    ),
                  ),
                  Positioned.fill(
                    child: _ArtCard(
                      width: w * 0.68,
                      height: h * 0.7,
                      angle: -1,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFFFFF), Color(0xFFF8F3EA)],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF2B63D),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 18),
                          _Line(width: 140),
                          const SizedBox(height: 14),
                          _Line(width: 112),
                          const SizedBox(height: 14),
                          _Line(width: 126),
                          const Spacer(),
                          Container(
                            width: 80,
                            height: 22,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDDE3F0),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: w * 0.08,
              bottom: h * 0.1,
              child: Transform.rotate(
                angle: 14 * math.pi / 180,
                child: const Icon(
                  Icons.star_rounded,
                  size: 54,
                  color: Color(0xFFF2B63D),
                  shadows: [
                    Shadow(
                      color: Color(0x998A5A00),
                      offset: Offset(3, 5),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 14,
    decoration: BoxDecoration(
      color: const Color(0xFFD9DEEC),
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

class _ArtThree extends StatelessWidget {
  const _ArtThree();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final w = constraints.maxWidth;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 0,
              child: Transform.rotate(
                angle: -4 * math.pi / 180,
                child: appOwl(width: w * 0.54, height: h * 0.52),
              ),
            ),
            Positioned(
              left: w * 0.08,
              right: w * 0.08,
              top: h * 0.5,
              height: h * 0.42,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  gradient: context.isDark ? AppGradients.cardDark : AppGradients.card,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: context.palette.border),
                  boxShadow: context.softShadow,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '1.58',
                      style: context.text.headlineLarge?.copyWith(
                        fontSize: 64,
                        height: 1,
                        letterSpacing: -3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Pill('Target 1.50'),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 6,
              top: h * 0.42,
              child: Transform.rotate(
                angle: -14 * math.pi / 180,
                child: const Icon(
                  Icons.star_rounded,
                  size: 72,
                  color: Color(0xFFF2B63D),
                  shadows: [
                    Shadow(
                      color: Color(0x998A5A00),
                      offset: Offset(4, 7),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 4,
              top: h * 0.18,
              child: Transform.rotate(
                angle: 8 * math.pi / 180,
                child: const Icon(
                  Icons.star_rounded,
                  size: 32,
                  color: Color(0xFFF2B63D),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 0,
              child: Transform.rotate(
                angle: 16 * math.pi / 180,
                child: const Icon(
                  Icons.star_rounded,
                  size: 52,
                  color: Color(0xFFF2B63D),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SetupPage extends StatelessWidget {
  const _SetupPage({
    required this.nameController,
    required this.busy,
    required this.onReplay,
    required this.onStart,
    required this.onSkip,
  });

  final TextEditingController nameController;
  final bool busy;
  final VoidCallback onReplay;
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
      child: Column(
        children: [
          SizedBox(
            height: 34,
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onReplay,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.chevron_left_rounded, size: 20, color: p.ink),
                      Text(
                        'Replay',
                        style: TextStyle(
                          fontFamily: AppTheme.font,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  'Almost there',
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const SizedBox(height: 8),
          const _StepProgress(value: 1),
          const SizedBox(height: 24),
          SizedBox(
            width: 124,
            height: 124,
            child: Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: p.isDark ? 0.10 : 0.9),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    stops: const [0.3, 0.72],
                  ),
                ),
                child: appOwl(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'What’s your name?',
            textAlign: TextAlign.center,
            style: context.text.headlineLarge?.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 8),
          Text(
            'Only used for your greeting. Nothing leaves this device.',
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(
              fontSize: 13.5,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: nameController,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => busy ? null : onStart(),
            decoration: const InputDecoration(
              hintText: 'Your name',
              counterText: '',
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            ),
          ),
          const SizedBox(height: 16),
          ClayButton(label: 'Start studying', onTap: busy ? null : onStart),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: busy ? null : onSkip,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              child: Text(
                'Skip for now',
                style: TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.muted,
                ),
              ),
            ),
          ),
          const Spacer(),
        ],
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
              padding: const EdgeInsets.all(24),
              child: AppCard(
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
      ),
    );
  }
}
