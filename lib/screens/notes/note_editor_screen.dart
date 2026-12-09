import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../data/models/note.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, this.note, this.subjectId});

  final Note? note;
  final int? subjectId;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _content;
  int? _subjectId;
  int? _noteId;
  late bool _pinned;
  bool _dirty = false;
  bool _saving = false;
  AppState? _state;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    _noteId = note?.id;
    _title = TextEditingController(text: note?.title ?? '');
    _content = TextEditingController(text: note?.content ?? '');
    _subjectId = note?.subjectId ?? widget.subjectId;
    _pinned = note?.pinned ?? false;
    _title.addListener(_markDirty);
    _content.addListener(_markDirty);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _state = AppScope.read(context);
  }

  void _markDirty() {
    if (mounted) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    // Never lose a thought: quietly persist any unsaved draft.
    if (_dirty) {
      final state = _state;
      if (state != null &&
          (_title.text.trim().isNotEmpty || _content.text.trim().isNotEmpty)) {
        unawaited(_persist(state, pop: false));
      }
    }
    _title.removeListener(_markDirty);
    _content.removeListener(_markDirty);
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _persist(AppState state, {required bool pop}) async {
    final now = DateTime.now();
    final note = Note(
      id: _noteId,
      subjectId: _subjectId,
      title: _title.text.trim().isEmpty ? 'Untitled note' : _title.text,
      content: _content.text,
      pinned: _pinned,
      createdAt: widget.note?.createdAt ?? now,
      updatedAt: now,
    );
    _noteId = await state.saveNote(note);
    _dirty = false;
    if (pop && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty && _content.text.trim().isEmpty) {
      showSnack(
        context,
        'Write something first, or press back to leave.',
        icon: Icons.edit_note_rounded,
      );
      return;
    }
    setState(() => _saving = true);
    final state = AppScope.read(context);
    try {
      await _persist(state, pop: true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(
          context,
          'Could not save this note. Please try again.',
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final state = AppScope.of(context);
    final subject = state.subjectById(_subjectId);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        showDots: false,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () async {
                        if (_dirty &&
                            (_title.text.trim().isNotEmpty ||
                                _content.text.trim().isNotEmpty)) {
                          await _persist(state, pop: true);
                        } else if (mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _noteId == null ? 'New note' : 'Editing note',
                            style: context.text.titleMedium,
                          ),
                          Text(
                            subject?.name ?? 'General note',
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CircleIconButton(
                      icon: _pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      filled: _pinned,
                      onPressed: () {
                        setState(() {
                          _pinned = !_pinned;
                          _dirty = true;
                        });
                      },
                      tooltip: _pinned ? 'Unpin note' : 'Pin note',
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.check_rounded,
                      filled: true,
                      onPressed: _saving ? null : () => unawaited(_save()),
                      tooltip: 'Save note',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _title,
                        style: context.text.headlineLarge?.copyWith(
                          fontSize: 26,
                        ),
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Note title',
                          hintStyle: context.text.headlineLarge?.copyWith(
                            fontSize: 26,
                            color: palette.faint.withValues(alpha: 0.7),
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: StudiqDropdown<int>(
                              label: 'Subject',
                              value: _subjectId,
                              items: [
                                for (final item in state.subjects)
                                  DropdownOption(
                                    value: item.id!,
                                    label: item.name,
                                  ),
                              ],
                              includeNull: true,
                              nullLabel: 'General note',
                              onChanged: (value) => setState(() {
                                _subjectId = value;
                                _dirty = true;
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SoftDivider(),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _content,
                        style: context.text.bodyLarge?.copyWith(
                          fontSize: 15,
                          height: 1.65,
                        ),
                        maxLines: null,
                        minLines: 18,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Write freely. Formulas, quotes, summaries — it all stays offline on this device.',
                          hintStyle: context.text.bodyLarge?.copyWith(
                            color: palette.faint,
                            fontSize: 14,
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  10 + MediaQuery.paddingOf(context).bottom * 0.2,
                ),
                decoration: BoxDecoration(
                  color: palette.surface.withValues(alpha: 0.9),
                  border: Border(top: BorderSide(color: palette.border)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 14,
                      color: palette.faint,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_content.text.trim().isEmpty ? 0 : _content.text.trim().split(RegExp(r'\s+')).length} words · saved on this device',
                        style: context.text.bodySmall?.copyWith(fontSize: 10.8),
                      ),
                    ),
                    if (_dirty)
                      Text(
                        'Unsaved',
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: palette.warning,
                        ),
                      )
                    else
                      Text(
                        'Saved',
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: palette.success,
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
