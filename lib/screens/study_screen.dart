import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../services/document_extractor.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';
import 'smart_review_screen.dart';

bool _importing = false;

Future<void> importFromPicker(BuildContext context) async {
  if (_importing) return;
  final controller = AppScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  PlatformFile? file;
  try {
    file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: DocumentExtractor.supportedExtensions,
    );
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the file picker.')),
    );
    return;
  }
  if (file == null) return;

  Uint8List bytes;
  try {
    // Reading bytes (rather than a path) works for both normal files and
    // Android content URIs, which have no usable filesystem path.
    bytes = await file.readAsBytes();
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('STUDIQ could not read that file.')),
    );
    return;
  }
  if (bytes.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text('That file is empty.')),
    );
    return;
  }
  if (!context.mounted) return;

  _importing = true;
  final navigator = Navigator.of(context, rootNavigator: true);
  var dialogOpen = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Reading your document...',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String? failure;
  ImportOutcome? outcome;
  try {
    outcome = await controller.importMaterial(
      bytes: bytes,
      fileName: file.name,
    );
  } on ExtractionException catch (e) {
    failure = e.message;
  } catch (_) {
    failure = 'Something went wrong while processing this file.';
  } finally {
    if (dialogOpen) {
      dialogOpen = false;
      navigator.pop();
    }
    _importing = false;
  }
  if (!context.mounted) return;
  if (failure != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Could not use this file'),
        content: Text(failure!),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }
  if (outcome == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        'Found ${outcome.facts} items and built ${outcome.items} study activities.',
      ),
    ),
  );
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MaterialScreen(materialId: outcome!.materialId),
    ),
  );
}

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    return PageScaffold(
      title: 'Study',
      subtitle: 'Your reviewers, turned into games.',
      floating: FloatingActionButton.extended(
        onPressed: () => importFromPicker(context),
        icon: const Icon(Icons.upload_file_rounded),
        label: const Text('Upload'),
      ),
      children: [
        AppCard(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SmartReviewScreen()),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.palette.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: context.palette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Smart Review', style: context.text.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      'Practice cards that are due today',
                      style: context.text.bodySmall?.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.palette.faint),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
          decoration: InputDecoration(
            hintText: 'Search materials',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: context.palette.surfaceStrong.withValues(
              alpha: context.palette.isDark ? 0.06 : 1,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Loader<List<MaterialSummary>>(
          load: c.repo.listMaterials,
          builder: (context, list) {
            if (list.isEmpty) {
              return AppCard(
                child: EmptyState(
                  icon: Icons.menu_book_rounded,
                  title: 'Upload your first reviewer',
                  message: 'Choose a PDF, DOCX or TXT file. Everything is processed on your device, with no internet needed.',
                  actionLabel: 'Choose a file',
                  onAction: () => importFromPicker(context),
                ),
              );
            }
            final totalActivities = list.fold<int>(
              0,
              (sum, m) => sum + m.itemCount,
            );
            final totalCards = list.fold<int>(0, (sum, m) => sum + m.cardCount);
            final knownCards = list.fold<int>(
              0,
              (sum, m) => sum + m.knownCount,
            );
            final totalMistakes = list.fold<int>(
              0,
              (sum, m) => sum + m.mistakeCount,
            );
            final mastery = totalCards == 0 ? 0.0 : knownCards / totalCards;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeroCard(
                  builder: (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Learning overview', style: context.text.titleSmall),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _OverviewMetric(
                            label: 'Materials',
                            value: '${list.length}',
                          ),
                          _OverviewMetric(
                            label: 'Activities',
                            value: '$totalActivities',
                          ),
                          _OverviewMetric(
                            label: 'To review',
                            value: '$totalMistakes',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Flashcard mastery',
                              style: context.text.bodySmall,
                            ),
                          ),
                          Text(
                            '${(mastery * 100).round()}%',
                            style: context.text.labelLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      SlimProgress(value: mastery),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final m in list.where(
                  (m) => m.title.toLowerCase().contains(_query),
                )) ...[_LibraryCard(material: m), const SizedBox(height: 12)],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: context.text.titleLarge),
        Text(
          label,
          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
        ),
      ],
    ),
  );
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({required this.material});

  final MaterialSummary material;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MaterialScreen(materialId: material.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  material.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Pill(material.fileType.toUpperCase()),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${material.factCount} key items  ·  ${material.itemCount} activities',
            style: context.text.bodySmall?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 12),
          SlimProgress(value: material.mastery),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${(material.mastery * 100).round()}% known',
                style: context.text.labelMedium,
              ),
              const Spacer(),
              if (material.mistakeCount > 0)
                Pill(
                  '${material.mistakeCount} to review',
                  color: p.danger,
                  background: p.dangerSoft,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
