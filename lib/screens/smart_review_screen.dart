import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../services/spaced_repetition.dart';
import '../services/study_preferences.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';

class SmartReviewScreen extends StatefulWidget {
  const SmartReviewScreen({super.key});

  @override
  State<SmartReviewScreen> createState() => _SmartReviewScreenState();
}

class _SmartReviewScreenState extends State<SmartReviewScreen> {
  List<Map<String, Object?>> _cards = [];
  int _index = 0;
  bool _loading = true;
  bool _flipped = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).repo;
    final materials = await repo.listMaterials();
    for (final material in materials) {
      await repo.initializeReviewSchedules(material.id);
    }
    final cards = await repo.dueReviewCards();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _index = 0;
      _flipped = false;
      _loading = false;
    });
  }

  Future<void> _rate(ReviewRating rating) async {
    if (_saving || _cards.isEmpty) return;
    _saving = true;
    try {
      final card = _cards[_index];
      final schedule = ReviewSchedule(
        intervalDays: (card['interval_days'] as int?) ?? 0,
        repetitions: (card['repetitions'] as int?) ?? 0,
        ease: (card['ease'] as num?)?.toDouble() ?? 2.5,
        dueAt: DateTime.fromMillisecondsSinceEpoch(card['due_at'] as int),
      ).rate(rating);
      await AppScope.read(context).repo.saveReviewSchedule(
        itemId: card['id'] as int,
        intervalDays: schedule.intervalDays,
        repetitions: schedule.repetitions,
        ease: schedule.ease,
        dueAt: schedule.dueAt,
      );
      if (!mounted) return;
      if (_index >= _cards.length - 1) {
        await _load();
      } else {
        setState(() {
          _index++;
          _flipped = false;
        });
      }
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final controller = AppScope.of(context);
    final flashcardsOn = controller.studyPreferences.has(StudyMethod.flashcards);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              SubHeader(
                title: 'Smart Review',
                subtitle: 'Review at spaced intervals',
                onBack: () => Navigator.of(context).maybePop(),
                trailing: [
                  if (flashcardsOn && !_loading && _cards.isNotEmpty)
                    Pill('${_index + 1} / ${_cards.length}'),
                ],
              ),
              Expanded(
                child: !flashcardsOn
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                        children: [
                          AppCard(
                            margin: EdgeInsets.zero,
                            child: EmptyState(
                              icon: Icons.style_rounded,
                              title: 'Flashcards are turned off',
                              message: 'Smart Review uses flashcards.',
                              actionLabel: 'Turn on flashcards',
                              onAction: () {
                                final c = AppScope.read(context);
                                c.setStudyMethods({
                                  ...c.studyPreferences.enabled,
                                  StudyMethod.flashcards,
                                });
                              },
                            ),
                          ),
                        ],
                      )
                    : _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _cards.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                        children: [
                          AppCard(
                            margin: EdgeInsets.zero,
                            child: EmptyState(
                              icon: Icons.check_circle_outline_rounded,
                              title: 'You are all caught up!',
                              message:
                                  'No flashcards are due right now. New cards '
                                  'appear here when you add study materials.',
                              actionLabel: 'Refresh',
                              onAction: _load,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              'Next review dates are calculated and saved on '
                              'this device. “Again” schedules the card for '
                              'tomorrow.',
                              style: context.text.bodySmall?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                height: 1.5,
                                color: p.muted,
                              ),
                            ),
                          ),
                        ],
                      )
                    : _reviewBody(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reviewBody(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SlimProgress(
            value: (_index + 1) / _cards.length,
            height: 6,
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenH = MediaQuery.sizeOf(context).height;
              final available = constraints.maxHeight;
              final outerHeight = math.min(
                math.min(screenH * 0.44, 380.0) + 56,
                math.max(206.0, available),
              );
              return Center(child: _card(context, outerHeight));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 10),
                child: Text(
                  'How well did you remember it?',
                  style: context.text.titleSmall?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: ClayButton(
                      label: 'Again',
                      style: ClayButtonStyle.danger,
                      onTap: _saving ? null : () => _rate(ReviewRating.again),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayButton(
                      label: 'Hard',
                      style: ClayButtonStyle.ghost,
                      onTap: _saving ? null : () => _rate(ReviewRating.hard),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClayButton(
                      label: 'Good',
                      style: ClayButtonStyle.primary,
                      onTap: _saving ? null : () => _rate(ReviewRating.good),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClayButton(
                      label: 'Easy',
                      style: ClayButtonStyle.teal,
                      onTap: _saving ? null : () => _rate(ReviewRating.easy),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Next review dates are calculated and saved on this device. '
                '“Again” schedules the card for tomorrow.',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                  color: p.muted,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, double outerHeight) {
    final p = context.palette;
    final card = _cards[_index];
    final prompt = ((card['prompt'] as String?) ?? '').trim();
    final answer = ((card['answer'] as String?) ?? '').trim();

    Widget face({
      required String label,
      required String text,
      required String note,
      required double fontSize,
      Gradient? gradient,
      Color? color,
    }) => Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? const Color(0xFF1B2444)) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: p.isDark ? Colors.white.withValues(alpha: 0.08) : p.border,
        ),
        boxShadow: context.softShadow,
      ),
      child: Column(
        children: [
          Caption(label),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.font,
                    fontSize: fontSize,
                    height: 1.24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: p.ink,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: p.muted,
            ),
          ),
        ],
      ),
    );

    final front = face(
      label: 'Question',
      text: prompt,
      note: 'Tap card to reveal answer',
      fontSize: prompt.length > 140 ? 21 : 28,
      color: p.isDark ? const Color(0xFF1B2444) : Colors.white,
    );
    final back = face(
      label: 'Answer',
      text: answer,
      note: 'Tap card to see question',
      fontSize: answer.length > 140 ? 21 : 28,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: p.isDark
            ? [
                const Color(0xFF4FE0A0).withValues(alpha: 0.14),
                p.surfaceStrong,
              ]
            : [const Color(0xB3B4EAD0), p.surface],
      ),
    );

    Widget underlay(Color color, double degrees) => Positioned.fill(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 28),
        child: Transform.rotate(
          angle: degrees * math.pi / 180,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: context.softShadow,
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: outerHeight,
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            underlay(const Color(0xFF8B6FD0), 6),
            underlay(const Color(0xFF2A9D9F), -5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 28),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _flipped = !_flipped),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: _flipped ? 1 : 0),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    if (value <= 0) return front;
                    if (value >= 1) return back;
                    final angle = value * math.pi;
                    final showBack = value > 0.5;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(angle),
                      child: showBack
                          ? Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()..rotateY(math.pi),
                              child: back,
                            )
                          : front,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
