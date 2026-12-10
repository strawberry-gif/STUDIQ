import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool? _notificationsOn;

  @override
  void initState() {
    super.initState();
    _checkNotifications();
  }

  Future<void> _checkNotifications() async {
    final c = AppScope.read(context);
    final on = await c.notifications.areEnabled();
    if (mounted) setState(() => _notificationsOn = on);
  }

  Future<void> _editName(AppController c) async {
    final name = await promptText(
      context,
      title: 'Your name',
      initial: c.userName,
      hint: 'How should STUDIQ greet you?',
    );
    if (name != null) await c.setUserName(name);
  }

  Future<void> _customScale(AppController c) async {
    final current = c.gradeScale;
    final name = TextEditingController(
      text: GradeScale.presets.any((s) => s.name == current.name)
          ? 'My grading system'
          : current.name,
    );
    final best = TextEditingController(text: '${current.best}');
    final worst = TextEditingController(text: '${current.worst}');
    final passing = TextEditingController(text: '${current.passing}');
    final formKey = GlobalKey<FormState>();
    double? parse(String? v) =>
        double.tryParse((v ?? '').trim().replaceAll(',', '.'));
    String? number(String? v) => parse(v) == null ? 'Enter a number' : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom grading system'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: best,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Best grade'),
                  validator: number,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: worst,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Lowest grade'),
                  validator: number,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: passing,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Passing grade'),
                  validator: (v) {
                    final n = parse(v);
                    final b = parse(best.text);
                    final w = parse(worst.text);
                    if (n == null) return 'Enter a number';
                    if (b != null && w != null) {
                      final lo = b < w ? b : w;
                      final hi = b < w ? w : b;
                      if (n < lo || n > hi) return 'Must be within the range';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              if (parse(best.text) == parse(worst.text)) {
                showMessage(ctx, 'Best and lowest grade must be different.');
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await c.setGradeScale(
        GradeScale(
          name: name.text.trim(),
          best: parse(best.text)!,
          worst: parse(worst.text)!,
          passing: parse(passing.text)!,
        ),
      );
    }
    name.dispose();
    best.dispose();
    worst.dispose();
    passing.dispose();
  }

  Future<void> _erase(AppController c) async {
    final ok = await confirmAction(
      context,
      title: 'Erase all data?',
      message:
          'This deletes every study material, score, grade and focus session from this device. It cannot be undone.',
      confirmLabel: 'Erase everything',
      destructive: true,
    );
    if (!ok) return;
    await c.eraseEverything();
    if (mounted) showMessage(context, 'All data was erased.');
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = context.palette;
    final scale = c.gradeScale;
    final isPreset = GradeScale.presets.any((s) => s.name == scale.name);
    return PageScaffold(
      title: 'Profile',
      subtitle: 'Made to work without internet.',
      children: [
        AppCard(
          onTap: () => _editName(c),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: p.accentSoft,
                child: Text(
                  c.userName.isEmpty ? 'S' : c.userName[0].toUpperCase(),
                  style: context.text.titleLarge?.copyWith(color: p.accentDeep),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.userName.isEmpty ? 'Add your name' : c.userName,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      'No account needed. Your data stays on this device.',
                      style: context.text.bodySmall?.copyWith(color: p.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.edit_outlined, color: p.faint),
            ],
          ),
        ),
        const SectionLabel('Appearance'),
        AppCard(
          child: PillSegments<ThemeMode>(
            options: const [
              PillOption(ThemeMode.system, 'System'),
              PillOption(ThemeMode.light, 'Light'),
              PillOption(ThemeMode.dark, 'Dark'),
            ],
            selected: c.themeMode,
            onChanged: c.setThemeMode,
          ),
        ),
        const SectionLabel('Grading system'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              for (final preset in GradeScale.presets)
                ListTile(
                  title: Text(preset.name),
                  subtitle: Text('Passing: ${preset.format(preset.passing)}'),
                  trailing: scale.name == preset.name
                      ? Icon(Icons.check_circle_rounded, color: p.accent)
                      : Icon(Icons.circle_outlined, color: p.faint),
                  onTap: () => c.setGradeScale(preset),
                ),
              ListTile(
                title: Text(isPreset ? 'Custom...' : scale.name),
                subtitle: Text(
                  isPreset
                      ? 'Set your own range and passing grade'
                      : '${scale.format(scale.best)} best, ${scale.format(scale.worst)} lowest, passing ${scale.format(scale.passing)}',
                ),
                trailing: isPreset
                    ? Icon(Icons.chevron_right_rounded, color: p.faint)
                    : Icon(Icons.check_circle_rounded, color: p.accent),
                onTap: () => _customScale(c),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Text(
            'Changing the system does not convert grades you already entered.',
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
        ),
        const SectionLabel('Notifications'),
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _notificationsOn == true
                      ? 'Timer alerts are on'
                      : 'Timer alerts are off',
                  style: context.text.titleSmall,
                ),
              ),
              if (_notificationsOn != true)
                TextButton(
                  onPressed: () async {
                    await c.notifications.requestPermission();
                    await _checkNotifications();
                  },
                  child: const Text('Allow'),
                ),
            ],
          ),
        ),
        const SectionLabel('Data'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STUDIQ works fully offline. Documents, extracted text, questions, scores, grades and focus sessions are stored only on this phone.',
                style: context.text.bodySmall?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _erase(c),
                style: OutlinedButton.styleFrom(foregroundColor: p.danger),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Erase all data'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
