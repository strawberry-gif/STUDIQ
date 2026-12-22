import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/design.dart';
import '../services/document_extractor.dart';
import '../state/app_controller.dart';
import '../widgets/ui.dart';
import 'material_screen.dart';

enum _UploadKind {
  both('Both'),
  flashcards('Flashcards'),
  quiz('Quiz');

  const _UploadKind(this.label);
  final String label;
}

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

void openUploadScreen(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const UploadScreen()));
}

class _UploadScreenState extends State<UploadScreen> {
  final _notes = TextEditingController();
  PlatformFile? _file;
  _UploadKind _kind = _UploadKind.both;
  bool _busy = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  StudySetKind get _studySetKind => switch (_kind) {
    _UploadKind.both => StudySetKind.both,
    _UploadKind.flashcards => StudySetKind.flashcards,
    _UploadKind.quiz => StudySetKind.quiz,
  };

  Future<void> _pickFile() async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: DocumentExtractor.supportedExtensions,
      );
      if (!mounted || file == null) return;
      setState(() => _file = file);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not open the file picker.');
    }
  }

  Future<void> _generate() async {
    if (_busy) return;
    final notes = _notes.text.trim();
    if (_file == null && notes.length < 20) {
      showMessage(context, 'Add a file or paste some notes first');
      return;
    }

    Uint8List bytes;
    String fileName;
    try {
      if (_file != null) {
        bytes = await _file!.readAsBytes();
        fileName = _file!.name;
      } else {
        bytes = Uint8List.fromList(utf8.encode(notes));
        fileName = 'Pasted notes.txt';
      }
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'STUDIQ could not read that file.');
      return;
    }
    if (!mounted) return;
    if (bytes.isEmpty) {
      showMessage(context, 'That file is empty.');
      return;
    }
    if (bytes.length > 25 * 1024 * 1024) {
      showMessage(
        context,
        'This file is larger than 25 MB. Choose a smaller file.',
      );
      return;
    }

    final controller = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final notesTitle = _file == null;
    setState(() => _busy = true);

    String? failure;
    ImportOutcome? outcome;
    try {
      outcome = await controller.importMaterial(
        bytes: bytes,
        fileName: fileName,
        kind: _studySetKind,
      );
    } on ExtractionException catch (e) {
      failure = e.message;
    } catch (_) {
      failure = 'Something went wrong while processing this file.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (failure != null) {
      await _showFailure(failure, notesTitle: notesTitle);
      return;
    }
    if (outcome == null) return;
    final imported = outcome;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MaterialScreen(materialId: imported.materialId),
      ),
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Found ${imported.facts} items and built ${imported.items} study activities.',
        ),
      ),
    );
  }

  Future<void> _showFailure(String message, {required bool notesTitle}) {
    return showClaySheet<void>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            notesTitle
                ? 'Could not use these notes'
                : 'Could not use this file',
            style: ctx.text.titleLarge?.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(message, style: ctx.text.bodySmall),
          const SizedBox(height: 16),
          ClayButton(label: 'OK', height: 50, onTap: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              SubHeader(
                title: 'Upload material',
                subtitle: 'Files stay on this device',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _DropZone(
                            fileName: _file?.name,
                            busy: _busy,
                            onPick: _pickFile,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Or paste your notes',
                                  style: TextStyle(
                                    fontFamily: AppTheme.font,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: p.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 100,
                                  child: TextField(
                                    controller: _notes,
                                    enabled: !_busy,
                                    expands: true,
                                    minLines: null,
                                    maxLines: null,
                                    textAlignVertical: TextAlignVertical.top,
                                    keyboardType: TextInputType.multiline,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    style: context.text.bodyMedium?.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Paste a chapter summary, definitions, or your own notes...',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SectionLabel('What to generate'),
                    AppCard(
                      child: PillSegments<_UploadKind>(
                        options: const [
                          PillOption(_UploadKind.both, 'Both'),
                          PillOption(_UploadKind.flashcards, 'Flashcards'),
                          PillOption(_UploadKind.quiz, 'Quiz'),
                        ],
                        selected: _kind,
                        height: 40,
                        fontSize: 12,
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _kind = value),
                      ),
                    ),
                    ClayButton(
                      label: _busy
                          ? 'Reading and generating…'
                          : 'Generate study set',
                      onTap: _busy ? null : _generate,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                      child: Text(
                        'STUDIQ reads the text, finds key items, and builds '
                        'flashcards and questions. Everything runs offline.',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                          color: p.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({
    required this.fileName,
    required this.busy,
    required this.onPick,
  });

  final String? fileName;
  final bool busy;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(
        color: const Color(0xFF3553A4),
        radius: 28,
        strokeWidth: 2.5,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
        decoration: BoxDecoration(
          color: const Color(0xFF3553A4).withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF7896E4), Color(0xFF3553A4)],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  const BoxShadow(
                    color: Color(0xFF223878),
                    offset: Offset(0, 5),
                    blurRadius: 0,
                  ),
                  BoxShadow(
                    color: const Color(0xFF1B2444).withValues(alpha: 0.2),
                    offset: const Offset(8, 12),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: const Icon(
                Icons.upload_rounded,
                size: 32,
                color: Colors.white,
              ),
            ),
            Text(
              fileName ?? 'Drop a PDF, DOCX, TXT or MD',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Up to 25 MB · text is extracted locally',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: p.muted,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClayButton(
                label: 'Choose file',
                height: 40,
                fontSize: 13,
                onTap: busy ? null : onPick,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    const dash = 8.0;
    const gap = 5.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
