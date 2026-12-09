import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/backup_service.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/surfaces.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<BackupFile> _backups = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    try {
      final backups = await state.backup.listBackups();
      if (mounted) {
        setState(() {
          _backups = backups;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = AppScope.read(context);
    try {
      final backup = await state.backup.createBackup();
      await _load();
      if (!mounted) return;
      showSnack(context, 'Backup saved · ${_size(backup.size)}');
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Could not create a backup. Check free storage and try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(BackupFile backup) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(backup.path, mimeType: 'application/json')],
          subject: 'STUDIQ backup',
          text: 'STUDIQ backup from ${Dates.fullDate(backup.createdAt)}.',
        ),
      );
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Sharing is not available on this device.',
          icon: Icons.share_rounded,
        );
      }
    }
  }

  Future<void> _restoreFile(BackupFile backup) async {
    final confirmed = await _confirmRestore(backup.name);
    if (!confirmed) return;
    await _restoreText(await File(backup.path).readAsString());
  }

  Future<void> _import() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (file == null) return;
      String text;
      if (file.path != null) {
        text = await File(file.path!).readAsString();
      } else {
        text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      }
      final confirmed = await _confirmRestore(file.name);
      if (!confirmed) return;
      await _restoreText(text);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Could not open the file picker.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  Future<bool> _confirmRestore(String name) {
    return confirmDialog(
      context,
      title: 'Restore this backup?',
      message:
          'Your current library will be replaced by “$name”. Make a fresh backup first if you are unsure.',
      confirmLabel: 'Restore',
      icon: Icons.restore_rounded,
    );
  }

  Future<void> _restoreText(String text) async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = AppScope.read(context);
    try {
      await state.importBackup(text);
      await _load();
      if (mounted) {
        showSnack(context, 'Backup restored · ${state.recordCount} records');
      }
    } on BackupException catch (error) {
      if (mounted) {
        showSnack(context, error.message, icon: Icons.error_outline_rounded);
      }
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'That backup could not be restored.',
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(BackupFile backup) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete this backup?',
      message:
          '“${backup.name}” will be removed from this device. Your live STUDIQ data is not affected.',
      confirmLabel: 'Delete file',
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    final state = AppScope.read(context);
    await state.backup.deleteBackup(backup);
    await _load();
    if (mounted) showSnack(context, 'Backup deleted');
  }

  Future<void> _menu(BackupFile backup) async {
    await showActionMenu(
      context,
      title: backup.name,
      items: [
        ActionMenuItem(
          label: 'Share backup',
          icon: Icons.share_rounded,
          onTap: () => _share(backup),
        ),
        ActionMenuItem(
          label: 'Restore this backup',
          icon: Icons.restore_rounded,
          color: context.palette.warning,
          onTap: () => _restoreFile(backup),
        ),
        ActionMenuItem(
          label: 'Delete file',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () => _delete(backup),
        ),
      ],
    );
  }

  String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(
                  title: 'Backup & restore',
                  eyebrow: '${state.recordCount} local records',
                  subtitle: 'Export a portable JSON copy of your entire STUDIQ library.',
                  onBack: () => Navigator.of(context).pop(),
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
                            alpha: palette.isDark ? 0.5 : 0.78,
                          ),
                          palette.surface,
                        ],
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconTile(
                              icon: Icons.backup_rounded,
                              color: palette.accent,
                              size: 48,
                              iconSize: 23,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'A copy you control',
                                    style: context.text.headlineSmall?.copyWith(
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Save subjects, tasks, grades, notes, reviewers, focus sessions and settings in one file.',
                                    style: context.text.bodySmall?.copyWith(
                                      fontSize: 11.2,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: PrimaryButton(
                                label: _busy ? 'Working…' : 'Create backup',
                                icon: Icons.add_rounded,
                                loading: _busy,
                                height: 50,
                                onPressed: _busy ? null : _create,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: SecondaryButton(
                                label: 'Import file',
                                icon: Icons.file_open_rounded,
                                height: 50,
                                onPressed: _busy ? null : _import,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'On this device',
                  subtitle: _backups.isEmpty
                      ? 'Backups you create are stored in the app documents folder.'
                      : '${_backups.length} ${_backups.length == 1 ? 'backup' : 'backups'} · newest first',
                  actionLabel: 'Refresh',
                  onAction: _load,
                ),
                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                else if (_backups.isEmpty)
                  EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No backups yet',
                    message: 'Create your first backup before adding lots of grades or notes. It takes a moment.',
                    actionLabel: 'Create a backup',
                    onAction: _create,
                    compact: true,
                  )
                else
                  for (final backup in _backups)
                    StudiqCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(13, 12, 6, 12),
                      radius: AppRadius.panel,
                      onTap: () => _restoreFile(backup),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: palette.success.withValues(
                                alpha: palette.isDark ? 0.18 : 0.11,
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.description_outlined,
                              size: 21,
                              color: palette.success,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  backup.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleMedium?.copyWith(
                                    fontSize: 12.4,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${Dates.deadline(backup.createdAt)} · ${_size(backup.size)}',
                                  style: context.text.bodySmall?.copyWith(
                                    fontSize: 10.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _share(backup),
                            icon: Icon(
                              Icons.ios_share_rounded,
                              size: 19,
                              color: palette.accent,
                            ),
                            tooltip: 'Share backup',
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _menu(backup),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Icon(
                                Icons.more_vert_rounded,
                                size: 17,
                                color: palette.faint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 12),
                PremiumBanner(
                  title: 'Restoring is a full replacement',
                  message: 'A restore replaces every current record with the backup’s contents. STUDIQ asks for confirmation first and never sends the file anywhere.',
                  icon: Icons.info_outline_rounded,
                  color: palette.warning,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
