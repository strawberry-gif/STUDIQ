import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/design.dart';
import '../data/models.dart';
import '../services/document_extractor.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';

bool _importing = false;

Future<void> importFromPicker(BuildContext context) async {
  if (_importing) return;
  final controller = AppScope.read(context);
  final navigator = Navigator.of(context, rootNavigator: true);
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
  final path = file.path;
  if (path == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('STUDIQ could not access that file.')),
    );
    return;
  }
  _importing = true;
  if (!context.mounted) {
    _importing = false;
    return;
  }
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
  );
  String? failure;
  ImportOutcome? outcome;
  try {
    outcome = await controller.importMaterial(path: path, fileName: file.name);
  } on ExtractionException catch (e) {
    failure = e.message;
  } catch (_) {
    failure = 'Something went wrong while processing this file.';
  }
  navigator.pop();
  _importing = false;
  if (failure != null) {
    if (!context.mounted) return;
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
  if (outcome == null || !context.mounted) return;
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

class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key});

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
        Loader<List<MaterialSummary>>(
          load: c.repo.listMaterials,
          builder: (context, list) {
            if (list.isEmpty) {
              return AppCard(
                child: EmptyState(
                  icon: Icons.menu_book_rounded,
                  title: 'Upload your first reviewer',
                  message:
                      'Choose a PDF, DOCX or TXT file. Everything is processed on your device, with no internet needed.',
                  actionLabel: 'Choose a file',
                  onAction: () => importFromPicker(context),
                ),
              );
            }
            return Column(
              children: [
                for (final m in list) ...[
                  _LibraryCard(material: m),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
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
