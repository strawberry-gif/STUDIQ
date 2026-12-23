import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onProfile});

  final VoidCallback? onProfile;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _editName(AppController c) async {
    final controller = TextEditingController(text: c.userName);
    final name = await showClaySheet<String>(
      context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your name',
              style: ctx.text.titleLarge?.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Shown on your dashboard only.',
              style: ctx.text.bodySmall?.copyWith(
                fontSize: 12,
                color: ctx.palette.muted,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
              decoration: const InputDecoration(
                hintText: 'Your name',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ClayButton(
                    label: 'Cancel',
                    style: ClayButtonStyle.ghost,
                    height: 50,
                    onTap: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClayButton(
                    label: 'Save',
                    height: 50,
                    onTap: () => Navigator.pop(ctx, controller.text.trim()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name == null) return;
    if (name.isEmpty) {
      if (mounted) showMessage(context, 'Enter a name');
      return;
    }
    await c.setUserName(name);
    if (mounted) showMessage(context, 'Name updated');
  }

  Future<void> _pickProfilePhoto(AppController c) async {
    final XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1200,
      );
    } catch (_) {
      if (mounted) showMessage(context, 'Could not open the photo picker.');
      return;
    }
    if (picked == null) return;
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory(path.join(root.path, 'profile'));
    await folder.create(recursive: true);
    final ext = path.extension(picked.path).isEmpty
        ? '.jpg'
        : path.extension(picked.path);
    final destination = File(path.join(folder.path, 'profile_photo$ext'));
    try {
      final bytes = await picked.readAsBytes();
      await destination.writeAsBytes(bytes, flush: true);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save that image.');
      return;
    }
    final previous = c.profileImagePath;
    await c.setProfileImagePath(destination.path);
    if (previous != null && previous != destination.path) {
      try {
        await File(previous).delete();
      } catch (_) {}
    }
    if (mounted) showMessage(context, 'Profile picture updated.');
  }

  Future<void> _removeProfilePhoto(AppController c) async {
    final old = c.profileImagePath;
    await c.setProfileImagePath(null);
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    if (mounted) showMessage(context, 'Profile picture removed.');
  }

  Future<bool> _requestAlertPermission(AppController c) async {
    final granted = await c.notifications.requestPermission();
    if (!granted) {
      if (mounted) {
        showMessage(context, 'Notification permission was not granted.');
      }
      return false;
    }
    await c.notifications.requestExactAlarmPermission();
    return true;
  }

  Future<void> _toggleTimerAlerts(AppController c, bool value) async {
    if (value && !await _requestAlertPermission(c)) return;
    await c.setPomodoroConfig(
      c.pomodoro.config.copyWith(notificationsEnabled: value),
    );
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
    double? parse(String? v) {
      final parsed = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
      return parsed != null && parsed.isFinite ? parsed : null;
    }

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
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Best grade'),
                  validator: number,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: worst,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Lowest grade'),
                  validator: number,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: passing,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Passing grade',
                  ),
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
      final scale = GradeScale(
        name: name.text.trim(),
        best: parse(best.text)!,
        worst: parse(worst.text)!,
        passing: parse(passing.text)!,
      );
      if (!scale.isValidScale) {
        if (mounted) {
          showMessage(context, 'Enter a valid grading system.');
        }
      } else {
        try {
          await c.setGradeScale(scale);
          if (mounted) showMessage(context, 'Grading system saved.');
        } catch (_) {
          if (mounted) {
            showMessage(context, 'Could not save the grading system.');
          }
        }
      }
    }
    name.dispose();
    best.dispose();
    worst.dispose();
    passing.dispose();
  }

  Future<void> _editTransmutation(AppController c) async {
    final existing = c.transmutationTable;
    final controller = TextEditingController(
      text: existing.isEmpty
          ? '75,3.0\n90,1.75\n95,1.25\n100,1.0'
          : existing
                .map(
                  (r) =>
                      '${r.minimumPercentage.toStringAsFixed(r.minimumPercentage == r.minimumPercentage.roundToDouble() ? 0 : 1)},${r.grade}',
                )
                .join('\n'),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Percentage transmutation'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.multiline,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'minimum percentage,numerical grade',
            hintText: '75,3.0\n90,1.75\n95,1.25',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final rows = <GradeTransmutationRow>[];
      var valid = true;
      for (final line
          in controller.text
              .split(RegExp(r'\r?\n'))
              .where((l) => l.trim().isNotEmpty)) {
        final parts = line.split(',');
        if (parts.length != 2) {
          valid = false;
          break;
        }
        final minimum = double.tryParse(parts[0].trim().replaceAll(',', '.'));
        final grade = double.tryParse(parts[1].trim().replaceAll(',', '.'));
        if (minimum == null ||
            grade == null ||
            !minimum.isFinite ||
            !grade.isFinite ||
            minimum < 0 ||
            minimum > 100) {
          valid = false;
          break;
        }
        rows.add(
          GradeTransmutationRow(minimumPercentage: minimum, grade: grade),
        );
      }
      if (!valid || rows.isEmpty) {
        if (mounted) {
          showMessage(
            context,
            'Use valid percentage,grade lines (for example 75,3.0).',
          );
        }
      } else {
        final problem = c.gradeScale.transmutationProblem(rows);
        if (problem != null) {
          if (mounted) showMessage(context, problem);
        } else {
          try {
            await c.setTransmutationTable(rows);
            if (mounted) showMessage(context, 'Transmutation table saved.');
          } catch (_) {
            if (mounted) {
              showMessage(context, 'Could not save the transmutation table.');
            }
          }
        }
      }
    }
    controller.dispose();
  }

  Future<void> _backup(AppController c) async {
    final bytes = await c.exportDatabaseBytes();
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save STUDIQ backup',
      fileName: 'studiq-backup-${DateTime.now().millisecondsSinceEpoch}.db',
      bytes: bytes,
      mimeType: 'application/vnd.sqlite3',
    );
    if (uri == null) return;
    try {
      if (mounted) showMessage(context, 'Database backup saved.');
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save the backup.');
    }
  }

  Future<void> _restore(AppController c) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose STUDIQ backup',
      type: FileType.custom,
      allowedExtensions: const ['db'],
    );
    final file = files.isEmpty ? null : files.first;
    if (file == null || !mounted) return;
    final ok = await confirmAction(
      context,
      title: 'Restore backup?',
      message:
          'The current local database will be replaced by the selected backup. This cannot be undone.',
      confirmLabel: 'Restore',
      destructive: true,
    );
    if (!ok) return;
    try {
      await c.restoreDatabase(await file.readAsBytes());
      if (mounted) showMessage(context, 'Backup restored.');
    } catch (_) {
      if (mounted) showMessage(context, 'The backup could not be restored.');
    }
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

  Future<int> _recordCount(AppController c) async {
    final materials = await c.repo.listMaterials();
    final subjects = await c.repo.allSubjects();
    final sessions = await c.repo.pomodoroBetween(
      DateTime(2000),
      DateTime.now().add(const Duration(days: 1)),
    );
    return materials.length + subjects.length + sessions.length;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final p = context.palette;
    final scale = c.gradeScale;
    final isPreset = GradeScale.presets.any((s) => s.name == scale.name);
    final photo = c.profileImagePath;
    final hasPhoto = photo != null && photo.isNotEmpty;
    final initial = c.userName.trim().isEmpty
        ? 'S'
        : c.userName.trim()[0].toUpperCase();
    final transmutation = c.transmutationTable;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(onProfile: widget.onProfile),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                children: [
                  Text(
                    'Profile',
                    style: context.text.headlineLarge?.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Made to work without internet.',
                    style: context.text.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFB85AB4), Color(0xFF8A3A87)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.34),
                                offset: const Offset(2, 2),
                                blurRadius: 3,
                              ),
                              BoxShadow(
                                color: const Color(0xFF2B1C2E).withValues(
                                  alpha: 0.24,
                                ),
                                offset: const Offset(6, 10),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: hasPhoto
                              ? Image.file(
                                  File(photo),
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Text(
                                    initial,
                                    style: const TextStyle(
                                      fontFamily: AppTheme.font,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  initial,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.font,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.userName.isEmpty
                                    ? 'Add your name'
                                    : c.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'No account needed. Data stays on this device.',
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  color: p.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ClayIconButton(
                          icon: Icons.edit_outlined,
                          iconSize: 19,
                          tooltip: 'Edit name',
                          onTap: () => _editName(c),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                    child: Row(
                      children: [
                        ClayLink(
                          label: 'Add / change photo',
                          icon: Icons.photo_camera_outlined,
                          onTap: () => _pickProfilePhoto(c),
                        ),
                        if (hasPhoto) ...[
                          const SizedBox(width: 16),
                          ClayLink(
                            label: 'Remove',
                            color: p.muted,
                            onTap: () => _removeProfilePhoto(c),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SectionLabel('Appearance'),
                  AppCard(
                    child: PillSegments<ThemeMode>(
                      height: 46,
                      fontSize: 12.5,
                      options: const [
                        PillOption(
                          ThemeMode.light,
                          'Light',
                          icon: Icons.wb_sunny_outlined,
                        ),
                        PillOption(
                          ThemeMode.dark,
                          'Dark',
                          icon: Icons.dark_mode_outlined,
                        ),
                        PillOption(
                          ThemeMode.system,
                          'System',
                          icon: Icons.brightness_auto_outlined,
                        ),
                      ],
                      selected: c.themeMode,
                      onChanged: c.setThemeMode,
                    ),
                  ),
                  const SectionLabel('Grading system'),
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        _SystemRow(
                          icon: Icons.fact_check_outlined,
                          gradient: AppGradients.teal,
                          title: 'Philippine (1.00–5.00)',
                          subtitle:
                              'Passing: ${GradeScale.philippine.format(GradeScale.philippine.passing)}',
                          selected:
                              scale.name == GradeScale.philippine.name,
                          onTap: () => c.setGradeScale(GradeScale.philippine),
                        ),
                        _rowDivider(p),
                        _SystemRow(
                          icon: Icons.pie_chart_outline_rounded,
                          gradient: AppGradients.violet,
                          title: 'Percentage',
                          subtitle: 'Passing: 75%',
                          selected: scale.name == GradeScale.percentage.name,
                          onTap: () => c.setGradeScale(GradeScale.percentage),
                        ),
                        _rowDivider(p),
                        _SystemRow(
                          icon: Icons.grade_outlined,
                          gradient: AppGradients.blue,
                          title: 'GPA (0.00–4.00)',
                          subtitle: 'Passing: 1.00',
                          selected: scale.name == GradeScale.gpa4.name,
                          onTap: () => c.setGradeScale(GradeScale.gpa4),
                        ),
                        _rowDivider(p),
                        _SystemRow(
                          icon: Icons.tune_rounded,
                          gradient: AppGradients.gold,
                          title: 'Custom',
                          subtitle: 'Set your own range and passing grade',
                          selected: !isPreset,
                          showChevron: isPreset,
                          onTap: () => _customScale(c),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text(
                      'Changing the system does not convert grades you already entered.',
                      style: context.text.bodySmall?.copyWith(
                        fontSize: 11,
                        height: 1.5,
                        color: p.muted,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                    child: ClayLink(
                      label:
                          'Percentage transmutation table · ${transmutation.isEmpty ? 'Not configured' : '${transmutation.length} thresholds'}',
                      icon: Icons.table_chart_outlined,
                      color: p.muted,
                      fontSize: 11.5,
                      onTap: () => _editTransmutation(c),
                    ),
                  ),
                  const SectionLabel('Notifications'),
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    child: Column(
                      children: [
                        _ToggleRow(
                          icon: Icons.timer_outlined,
                          gradient: AppGradients.teal,
                          title: 'Timer alerts',
                          subtitle: 'When a focus session ends',
                          value: c.pomodoro.config.notificationsEnabled,
                          onChanged: (v) => _toggleTimerAlerts(c, v),
                        ),
                        _rowDivider(p),
                        _ToggleRow(
                          icon: Icons.campaign_outlined,
                          gradient: AppGradients.violet,
                          title: 'Review reminders',
                          subtitle: 'When cards are due',
                          value: c.reviewRemindersEnabled,
                          onChanged: (v) => c.setReviewReminders(v),
                        ),
                      ],
                    ),
                  ),
                  const SectionLabel('Data'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Offline storage',
                                    style: context.text.titleSmall?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Loader<int>(
                                    load: () => _recordCount(c),
                                    builder: (context, count) => Text(
                                      '$count records saved on this device',
                                      style: context.text.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Pill('Ready', icon: Icons.check_rounded),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ClayButton(
                                label: 'Back up',
                                icon: Icons.backup_outlined,
                                style: ClayButtonStyle.ghost,
                                height: 44,
                                radius: 16,
                                onTap: () => _backup(c),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ClayButton(
                                label: 'Restore',
                                icon: Icons.restore_rounded,
                                style: ClayButtonStyle.ghost,
                                height: 44,
                                radius: 16,
                                onTap: () => _restore(c),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClayButton(
                          label: 'Erase all data',
                          icon: Icons.delete_outline_rounded,
                          style: ClayButtonStyle.danger,
                          height: 52,
                          onTap: () => _erase(c),
                        ),
                      ],
                    ),
                  ),
                  const SectionLabel('About'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'STUDIQ',
                                    style: context.text.titleSmall?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Version 1.0.0 · Offline by design',
                                    style: context.text.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: p.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 44,
                              height: 44,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: p.accentSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: appOwl(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClayLink(
                          label: 'View welcome screens',
                          onTap: () => c.replayOnboarding(),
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

  Widget _rowDivider(StudiqPalette p) =>
      Divider(height: 1, color: p.border.withValues(alpha: 0.7));
}

class _SystemRow extends StatelessWidget {
  const _SystemRow({
    required this.icon,
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.onTap,
    this.showChevron = false,
  });

  final IconData icon;
  final Gradient gradient;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            IconTile(icon: icon, gradient: gradient, size: 36, iconSize: 18),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (selected)
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: p.accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: OrchidPalette.lightInk,
                ),
              )
            else if (showChevron)
              Icon(Icons.chevron_right_rounded, size: 22, color: p.muted),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Gradient gradient;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconTile(icon: icon, gradient: gradient, size: 36, iconSize: 18),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ClaySwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
