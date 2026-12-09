import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../navigation.dart';
import '../../services/companion_engine.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/owl.dart';
import '../../widgets/surfaces.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _openCompanion(BuildContext context) {
    return openCompanion(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final moment = state.companionMoment;
    final name = state.displayName.trim();

    return SafeArea(
      bottom: false,
      child: ScreenBody(
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: [
            ScreenHeader(
              title: 'More',
              eyebrow: 'Your space',
              subtitle:
                  'Every feature, setting and backup lives on this device.',
              actions: [
                CircleIconButton(
                  icon: Icons.settings_rounded,
                  onPressed: () => pushSettings(context),
                  tooltip: 'Settings',
                ),
              ],
            ),
            StudiqCard(
              padding: EdgeInsets.zero,
              clip: true,
              child: Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      palette.accentSoft.withValues(
                        alpha: palette.isDark ? 0.55 : 0.82,
                      ),
                      palette.surface,
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [palette.accent, palette.accentDeep],
                            ),
                            borderRadius: BorderRadius.circular(19),
                            boxShadow: [
                              BoxShadow(
                                color: palette.accent.withValues(alpha: 0.26),
                                blurRadius: 15,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: Text(
                            state.initials,
                            style: context.text.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontSize: 21,
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.isEmpty ? 'Your profile' : name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.headlineSmall?.copyWith(
                                  fontSize: 19,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                state.profileSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 11.4,
                                ),
                              ),
                              if (state.schoolName.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  state.schoolName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.6,
                                    color: palette.faint,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        CircleIconButton(
                          icon: Icons.edit_rounded,
                          onPressed: () => showProfileSheet(context),
                          size: 38,
                          iconSize: 17,
                          tooltip: 'Edit profile',
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    SoftDivider(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: StatBlock(
                            value: '${state.subjects.length}',
                            label: 'Subjects',
                            icon: Icons.menu_book_rounded,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${state.pendingTasks.length}',
                            label: 'Open tasks',
                            icon: Icons.task_alt_rounded,
                            color: palette.warning,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${state.studySessions.length}',
                            label: 'Focus sessions',
                            icon: Icons.timer_rounded,
                            color: palette.success,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${state.recordCount}',
                            label: 'Records',
                            icon: Icons.inventory_2_outlined,
                            color: palette.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            StudiqCard(
              padding: const EdgeInsets.all(15),
              onTap: () => _openCompanion(context),
              child: Row(
                children: [
                  CompanionOwl(mood: moment.mood, size: 62, animate: false),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Quill',
                              style: context.text.titleMedium?.copyWith(
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Tag(
                              label: moment.mood.label,
                              color: palette.accent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          moment.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 11.2,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: palette.faint,
                    size: 20,
                  ),
                ],
              ),
            ),
            SectionHeader(
              title: 'Your library',
              subtitle: 'Everything you have built, one tap away.',
            ),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              childAspectRatio: 1.58,
              children: [
                _FeatureTile(
                  icon: Icons.menu_book_rounded,
                  label: 'Subjects',
                  subtitle: '${state.subjects.length} saved',
                  color: const Color(0xFF6A55D8),
                  onTap: () => pushSubjects(context),
                ),
                _FeatureTile(
                  icon: Icons.grade_rounded,
                  label: 'Grades',
                  subtitle: state.overallAverage == null
                      ? 'No average yet'
                      : '${state.overallAverage!.round()}% overall',
                  color: const Color(0xFF2F9468),
                  onTap: () => pushGrades(context),
                ),
                _FeatureTile(
                  icon: Icons.flag_rounded,
                  label: 'Exams',
                  subtitle: '${state.upcomingExams.length} upcoming',
                  color: const Color(0xFFD25C4B),
                  onTap: () => pushExams(context),
                ),
                _FeatureTile(
                  icon: Icons.style_rounded,
                  label: 'Reviewers',
                  subtitle: plural(state.reviewers.length, 'deck'),
                  color: const Color(0xFF4C7CCB),
                  onTap: () => pushReviewers(context),
                ),
                _FeatureTile(
                  icon: Icons.sticky_note_2_rounded,
                  label: 'Notes',
                  subtitle: '${state.notes.length} saved',
                  color: const Color(0xFFC08A2E),
                  onTap: () => pushNotes(context),
                ),
                _FeatureTile(
                  icon: Icons.timer_rounded,
                  label: 'Focus',
                  subtitle: Dates.minutesLabel(state.todayStudyMinutes),
                  color: const Color(0xFF2B9C8D),
                  onTap: () => pushStudyTimer(context),
                ),
                _FeatureTile(
                  icon: Icons.notifications_active_rounded,
                  label: 'Reminders',
                  subtitle:
                      '${state.reminders.where((r) => r.enabled).length} active',
                  color: const Color(0xFFC25B8E),
                  onTap: () => pushReminders(context),
                ),
                _FeatureTile(
                  icon: Icons.insights_rounded,
                  label: 'Insights',
                  subtitle: '${state.studyStreak} day streak',
                  color: const Color(0xFF5361BE),
                  onTap: () => pushAnalytics(context),
                ),
              ],
            ),
            SectionHeader(
              title: 'Settings & data',
              subtitle: 'Shape STUDIQ around the way you study.',
            ),
            StudiqCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(
                children: [
                  InfoRow(
                    icon: Icons.tune_rounded,
                    title: 'Preferences',
                    subtitle: 'Theme, notifications, grading and focus goals',
                    onTap: () => pushSettings(context),
                    showChevron: true,
                  ),
                  SoftDivider(),
                  InfoRow(
                    icon: Icons.backup_rounded,
                    title: 'Backup & restore',
                    subtitle: 'Export or import your library as JSON',
                    onTap: () => pushBackup(context),
                    showChevron: true,
                  ),
                  SoftDivider(),
                  InfoRow(
                    icon: Icons.notifications_none_rounded,
                    title: 'Reminders',
                    subtitle:
                        '${state.reminders.length} ${state.reminders.length == 1 ? 'reminder' : 'reminders'}',
                    onTap: () => pushReminders(context),
                    showChevron: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PremiumBanner(
              title: 'Private by design',
              message: 'No login. No cloud. No tracking. Your subjects, grades, notes and focus history stay in a local SQLite database on this phone.',
              icon: Icons.lock_outline_rounded,
              color: palette.success,
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'STUDIQ · offline student workspace',
                style: context.text.labelSmall?.copyWith(
                  fontSize: 9.5,
                  letterSpacing: 1.2,
                  color: palette.faint,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return StudiqCard(
      padding: const EdgeInsets.all(13),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: palette.isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleMedium?.copyWith(fontSize: 13.2),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall?.copyWith(fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showProfileSheet(BuildContext context) {
  return showStudiqSheet<void>(
    context: context,
    builder: (_) => const _ProfileSheet(),
  );
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet();

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _school;
  late final TextEditingController _year;
  late final TextEditingController _semester;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    _name = TextEditingController(text: state.displayName);
    _school = TextEditingController(text: state.schoolName);
    _year = TextEditingController(text: state.academicYear);
    _semester = TextEditingController(text: state.semester);
  }

  @override
  void dispose() {
    _name.dispose();
    _school.dispose();
    _year.dispose();
    _semester.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await state.saveProfile(
        name: _name.text,
        school: _school.text,
        year: _year.text,
        semester: _semester.text,
      );
      if (mounted) {
        Navigator.of(context).pop();
        showSnack(context, 'Profile updated');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not update your profile.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SheetBody(
      footer: SheetActions(
        onCancel: () => Navigator.of(context).pop(),
        onSubmit: _save,
        submitLabel: 'Save profile',
        loading: _saving,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: 'Your profile',
              subtitle: 'Used only for greetings and your STUDIQ header.',
              icon: Icons.person_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 18),
            StudiqField(
              label: 'Display name',
              controller: _name,
              hint: 'How should STUDIQ address you?',
              icon: Icons.badge_outlined,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'A name helps make this feel like yours'
                  : null,
            ),
            const SizedBox(height: 14),
            StudiqField(
              label: 'School or university',
              controller: _school,
              hint: 'Optional',
              icon: Icons.account_balance_outlined,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StudiqField(
                    label: 'Academic year',
                    controller: _year,
                    hint: 'e.g. 2026',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StudiqField(
                    label: 'Semester',
                    controller: _semester,
                    hint: 'e.g. First',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'This information never leaves your device.',
              style: context.text.bodySmall?.copyWith(fontSize: 11),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
