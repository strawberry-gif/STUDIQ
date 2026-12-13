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
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool? _notificationsOn;
  final ImagePicker _picker = ImagePicker();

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

  Future<void> _pickProfilePhoto(AppController c) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1200,
    );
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
        await c.setTransmutationTable(rows);
        if (mounted) showMessage(context, 'Transmutation table saved.');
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
      message: 'The current local database will be replaced by the selected backup. This cannot be undone.',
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
      message: 'This deletes every study material, score, grade and focus session from this device. It cannot be undone.',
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
        HeroCard(
          builder: (context) => InkWell(
            onTap: () => _editName(c),
            child: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: context.palette.accentSoft,
                      backgroundImage:
                          c.profileImagePath != null &&
                              File(c.profileImagePath!).existsSync()
                          ? FileImage(File(c.profileImagePath!))
                          : null,
                      child:
                          c.profileImagePath == null ||
                              !File(c.profileImagePath!).existsSync()
                          ? Text(
                              c.userName.isEmpty
                                  ? 'S'
                                  : c.userName[0].toUpperCase(),
                              style: context.text.titleLarge?.copyWith(
                                color: context.palette.accentDeep,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: context.palette.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.photo_camera_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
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
                        style: context.text.bodySmall?.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.edit_outlined, color: context.palette.faint),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _pickProfilePhoto(c),
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: const Text('Add / change photo'),
              ),
              if (c.profileImagePath != null && c.profileImagePath!.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _removeProfilePhoto(c),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Remove'),
                ),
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
                title: const Text('Percentage transmutation table'),
                subtitle: Text(
                  c.transmutationTable.isEmpty
                      ? 'Not configured'
                      : '${c.transmutationTable.length} configured thresholds',
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: p.faint),
                onTap: () => _editTransmutation(c),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _backup(c),
                    icon: const Icon(Icons.backup_rounded),
                    label: const Text('Back up'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _restore(c),
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Restore'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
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
