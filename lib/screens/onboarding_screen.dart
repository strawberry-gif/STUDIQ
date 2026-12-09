import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/design.dart';
import '../core/utils.dart';
import '../services/companion_engine.dart';
import '../widgets/app_scope.dart';
import '../widgets/atmosphere.dart';
import '../widgets/controls.dart';
import '../widgets/fields.dart';
import '../widgets/owl.dart';
import '../widgets/surfaces.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pageCount = 3;

  final PageController _controller = PageController();
  final GlobalKey<FormState> _profileKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _school = TextEditingController();
  final TextEditingController _year = TextEditingController();

  int _page = 0;
  String _semester = '1st Semester';
  ThemeMode _themeMode = ThemeMode.system;
  bool _notifications = true;
  int _goal = 120;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year.text = now.month >= 6
        ? '${now.year}–${now.year + 1}'
        : '${now.year - 1}–${now.year}';
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    _school.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    HapticFeedback.selectionClick();
    if (_page == 1 && !(_profileKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_page == _pageCount - 1) {
      await _finish();
      return;
    }
    await _controller.nextPage(
      duration: AppMotion.slow,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    if (_saving) return;
    if (!(_profileKey.currentState?.validate() ?? false)) {
      await _controller.animateToPage(
        1,
        duration: AppMotion.slow,
        curve: Curves.easeOutCubic,
      );
      return;
    }
    setState(() => _saving = true);
    final state = AppScope.read(context);
    await state.finishOnboarding(
      name: _name.text,
      school: _school.text,
      year: _year.text,
      semester: _semester,
      themeMode: _themeMode,
      enableNotifications: _notifications,
      dailyGoalMinutes: _goal,
    );
    unawaited(state.syncNotifications());
    if (mounted) setState(() => _saving = false);
  }

  void _back() {
    if (_page == 0) return;
    _controller.previousPage(
      duration: AppMotion.slow,
      curve: Curves.easeOutCubic,
    );
  }

  void _skipToPreferences() {
    _controller.animateToPage(
      _pageCount - 1,
      duration: AppMotion.slow,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: Atmosphere(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: Row(
                  children: [
                    const AppLogo(size: 36, showWordmark: true),
                    const Spacer(),
                    if (_page < 2)
                      TextButton(
                        onPressed: _skipToPreferences,
                        style: TextButton.styleFrom(
                          foregroundColor: palette.muted,
                          textStyle: context.text.labelMedium,
                        ),
                        child: const Text('Skip'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
                child: Row(
                  children: [
                    for (var i = 0; i < _pageCount; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: AppMotion.normal,
                          height: 4,
                          margin: EdgeInsets.only(
                            right: i == _pageCount - 1 ? 0 : 6,
                          ),
                          decoration: BoxDecoration(
                            color: i <= _page ? palette.accent : palette.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (index) => setState(() => _page = index),
                  children: [
                    _WelcomePage(onBegin: _next),
                    _ProfilePage(
                      formKey: _profileKey,
                      name: _name,
                      school: _school,
                      year: _year,
                      semester: _semester,
                      onSemester: (value) => setState(() => _semester = value),
                    ),
                    _PreferencesPage(
                      themeMode: _themeMode,
                      onTheme: (mode) => setState(() => _themeMode = mode),
                      notifications: _notifications,
                      onNotifications: (value) =>
                          setState(() => _notifications = value),
                      goal: _goal,
                      onGoal: (value) => setState(() => _goal = value),
                      name: _name.text,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                child: Row(
                  children: [
                    if (_page > 0)
                      CircleIconButton(
                        icon: Icons.arrow_back_rounded,
                        onPressed: _back,
                        size: 48,
                        iconSize: 20,
                      ),
                    if (_page > 0) const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: switch (_page) {
                          0 => 'Get started',
                          1 => 'Continue',
                          _ => 'Enter STUDIQ',
                        },
                        icon: switch (_page) {
                          0 => Icons.arrow_forward_rounded,
                          1 => Icons.arrow_forward_rounded,
                          _ => Icons.auto_awesome_rounded,
                        },
                        loading: _saving,
                        onPressed: _saving ? null : () => unawaited(_next()),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'No account. No cloud. Everything stays on your device.',
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 10.8,
                    color: palette.faint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onBegin});

  final VoidCallback onBegin;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const features = [
      (icon: Icons.calendar_month_rounded, label: 'Timetable'),
      (icon: Icons.task_alt_rounded, label: 'Deadlines'),
      (icon: Icons.insights_rounded, label: 'Grades'),
      (icon: Icons.timer_rounded, label: 'Focus'),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Center(
            child: CompanionOwl(
              mood: CompanionMood.greeting,
              size: 188,
              animate: true,
              onTap: onBegin,
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                'MEET QUILL, YOUR STUDY COMPANION',
                style: context.text.labelSmall?.copyWith(
                  fontSize: 9.5,
                  letterSpacing: 1.1,
                  color: palette.accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Your academic life,\norganized.',
            style: context.text.displayLarge?.copyWith(height: 1.06),
          ),
          const SizedBox(height: 12),
          Text(
            'STUDIQ brings your subjects, schedule, tasks, exams, grades, notes and focus sessions into one calm, beautiful place.',
            style: context.text.bodyLarge?.copyWith(
              color: palette.muted,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final feature in features)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(feature.icon, size: 15, color: palette.accent),
                      const SizedBox(width: 6),
                      Text(feature.label, style: context.text.labelMedium),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          StudiqCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: palette.successSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    color: palette.success,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Private by design',
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'A local database on this phone — no login, no sync, no tracking.',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({
    required this.formKey,
    required this.name,
    required this.school,
    required this.year,
    required this.semester,
    required this.onSemester,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController name;
  final TextEditingController school;
  final TextEditingController year;
  final String semester;
  final ValueChanged<String> onSemester;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CapsLabel('Step 2 of 3'),
            const SizedBox(height: 8),
            Text('Make it yours.', style: context.text.displayMedium),
            const SizedBox(height: 8),
            Text(
              'A few details so your dashboard greets you properly. You can change everything later in Settings.',
              style: context.text.bodyMedium?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: 24),
            StudiqField(
              label: 'What should we call you?',
              controller: name,
              hint: 'Your name or nickname',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Let us know what to call you';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            StudiqField(
              label: 'School or university (optional)',
              controller: school,
              hint: 'e.g. Northfield University',
              icon: Icons.account_balance_outlined,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            StudiqField(
              label: 'Academic year (optional)',
              controller: year,
              hint: '2026–2027',
              icon: Icons.event_outlined,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.none,
            ),
            const SizedBox(height: 20),
            const CapsLabel('Semester'),
            const SizedBox(height: 8),
            ToggleSegment<String>(
              values: const ['1st Semester', '2nd Semester', 'Summer'],
              selected: semester,
              labelBuilder: (value) => switch (value) {
                '1st Semester' => 'First',
                '2nd Semester' => 'Second',
                _ => 'Summer',
              },
              onChanged: onSemester,
            ),
            const SizedBox(height: 22),
            StudiqCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [palette.accent, palette.accentDeep],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        initialsOf(name.text),
                        style: context.text.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.text.trim().isEmpty
                              ? 'Your profile preview'
                              : name.text.trim(),
                          style: context.text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            school.text.trim(),
                            semester,
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreferencesPage extends StatelessWidget {
  const _PreferencesPage({
    required this.themeMode,
    required this.onTheme,
    required this.notifications,
    required this.onNotifications,
    required this.goal,
    required this.onGoal,
    required this.name,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onTheme;
  final bool notifications;
  final ValueChanged<bool> onNotifications;
  final int goal;
  final ValueChanged<int> onGoal;
  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CapsLabel('Step 3 of 3'),
          const SizedBox(height: 8),
          Text('Set the atmosphere.', style: context.text.displayMedium),
          const SizedBox(height: 8),
          Text(
            'Choose how STUDIQ looks, and let Quill help you keep a gentle rhythm. You are always in control.',
            style: context.text.bodyMedium?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 24),
          const CapsLabel('Appearance'),
          const SizedBox(height: 8),
          Row(
            children: [
              _ThemeOption(
                icon: Icons.brightness_auto_rounded,
                label: 'System',
                selected: themeMode == ThemeMode.system,
                onTap: () => onTheme(ThemeMode.system),
              ),
              const SizedBox(width: 10),
              _ThemeOption(
                icon: Icons.light_mode_rounded,
                label: 'Light',
                selected: themeMode == ThemeMode.light,
                onTap: () => onTheme(ThemeMode.light),
              ),
              const SizedBox(width: 10),
              _ThemeOption(
                icon: Icons.dark_mode_rounded,
                label: 'Dark',
                selected: themeMode == ThemeMode.dark,
                onTap: () => onTheme(ThemeMode.dark),
              ),
            ],
          ),
          const SizedBox(height: 22),
          StudiqCard(
            padding: const EdgeInsets.all(4),
            child: SwitchListTile.adaptive(
              value: notifications,
              onChanged: onNotifications,
              activeTrackColor: palette.accent,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              secondary: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: palette.accent,
                  size: 20,
                ),
              ),
              title: Text('Gentle reminders', style: context.text.titleMedium),
              subtitle: Text(
                'Class, deadline and exam nudges. Off by default? Never — but you choose.',
                style: context.text.bodySmall,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: CapsLabel('Daily focus goal')),
              Text(
                Dates.minutesLabel(goal),
                style: context.text.labelMedium?.copyWith(
                  color: palette.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in const [30, 45, 60, 90, 120, 180])
                FilterPill(
                  label: Dates.minutesLabel(value),
                  selected: goal == value,
                  onTap: () => onGoal(value),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.accentSoft, palette.surface],
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: palette.accent.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                const CompanionOwl(
                  mood: CompanionMood.happy,
                  size: 74,
                  animate: false,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ready when you are${firstNameOf(name) == 'there' ? '' : ', ${firstNameOf(name)}'}.',
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Add your first subject and subject schedule. We will take it from there, one calm step at a time.',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.inner),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            color: selected ? palette.accentSoft : palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.inner),
            border: Border.all(
              color: selected
                  ? palette.accent.withValues(alpha: 0.5)
                  : palette.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? palette.accent : palette.muted,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: context.text.labelMedium?.copyWith(
                  fontSize: 12,
                  color: selected ? palette.accent : palette.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
