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
    return PageScaffold(
      title: 'Smart Review',
      subtitle: 'Review at spaced intervals to strengthen recall.',
      children: [
        if (!AppScope.of(context).studyPreferences.has(StudyMethod.flashcards))
          AppCard(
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
          )
        else if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_cards.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: 'You are all caught up!',
              message: 'No flashcards are due right now. New cards appear here when you add study materials.',
              actionLabel: 'Refresh',
              onAction: _load,
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Text('Due cards', style: context.text.titleMedium),
              ),
              Pill('${_index + 1} / ${_cards.length}'),
            ],
          ),
          const SizedBox(height: 10),
          SlimProgress(value: (_index + 1) / _cards.length),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.all(22),
            child: SizedBox(
              height: 260,
              child: InkWell(
                onTap: () => setState(() => _flipped = !_flipped),
                child: Column(
                  children: [
                    Pill(_flipped ? 'ANSWER' : 'QUESTION'),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Text(
                            (_cards[_index][_flipped ? 'answer' : 'prompt']
                                    as String?) ??
                                '',
                            textAlign: TextAlign.center,
                            style: context.text.titleLarge,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tap card to ${_flipped ? 'see question' : 'reveal answer'}',
                      style: context.text.bodySmall?.copyWith(color: p.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('How well did you remember it?', style: context.text.titleSmall),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => _rate(ReviewRating.again),
                  child: const Text('Again'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => _rate(ReviewRating.hard),
                  child: const Text('Hard'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : () => _rate(ReviewRating.good),
                  child: const Text('Good'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _saving ? null : () => _rate(ReviewRating.easy),
                  child: const Text('Easy'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Next review dates are calculated and saved on this device. “Again” schedules the card for tomorrow.',
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
        ],
      ],
    );
  }
}
