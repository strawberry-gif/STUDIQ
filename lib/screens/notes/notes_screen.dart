import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../data/models/note.dart';
import '../../navigation.dart';
import '../../state/app_state.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/fields.dart';
import '../../widgets/surfaces.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final TextEditingController _search = TextEditingController();
  int? _subjectFilter;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Note> _notesFor(AppState state) {
    var list = List<Note>.from(state.notes);
    if (_subjectFilter != null) {
      list = list.where((n) => n.subjectId == _subjectFilter).toList();
    }
    final query = _query.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list
          .where(
            (n) =>
                n.title.toLowerCase().contains(query) ||
                n.content.toLowerCase().contains(query),
          )
          .toList();
    }
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  Future<void> _menu(Note note) async {
    final state = AppScope.read(context);
    await showActionMenu(
      context,
      title: note.title,
      items: [
        ActionMenuItem(
          label: 'Open note',
          icon: Icons.edit_rounded,
          onTap: () => pushNoteEditor(context, note: note),
        ),
        ActionMenuItem(
          label: note.pinned ? 'Unpin note' : 'Pin note',
          icon: note.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
          color: context.palette.warning,
          onTap: () => state.toggleNotePin(note),
        ),
        ActionMenuItem(
          label: 'Delete note',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          onTap: () async {
            final confirmed = await confirmDialog(
              context,
              title: 'Delete this note?',
              message:
                  '“${note.title}” will be removed from this device. This cannot be undone.',
              icon: Icons.delete_outline_rounded,
            );
            if (confirmed) await state.deleteNote(note.id!);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final notes = _notesFor(state);
    final pinned = notes.where((n) => n.pinned).toList();
    final others = notes.where((n) => !n.pinned).toList();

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
                  title: 'Notes',
                  eyebrow: '${state.notes.length} saved',
                  subtitle: 'Everything stays offline on this device — no account, no cloud.',
                  onBack: () => Navigator.of(context).pop(),
                  actions: [
                    CircleIconButton(
                      icon: Icons.add_rounded,
                      filled: true,
                      onPressed: () => pushNoteEditor(context),
                      tooltip: 'New note',
                    ),
                  ],
                ),
                SearchInput(
                  controller: _search,
                  hint: 'Search titles and content',
                  onChanged: (value) => setState(() => _query = value),
                ),
                if (state.subjects.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        FilterPill(
                          label: 'All subjects',
                          selected: _subjectFilter == null,
                          onTap: () => setState(() => _subjectFilter = null),
                        ),
                        for (final subject in state.subjects) ...[
                          const SizedBox(width: 7),
                          FilterPill(
                            label: subject.name,
                            selected: _subjectFilter == subject.id,
                            onTap: () =>
                                setState(() => _subjectFilter = subject.id),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  StudiqCard(
                    padding: const EdgeInsets.all(15),
                    child: Row(
                      children: [
                        Expanded(
                          child: StatBlock(
                            value: '${state.notes.length}',
                            label: 'Total notes',
                            icon: Icons.sticky_note_2_rounded,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${pinned.length}',
                            label: 'Pinned',
                            icon: Icons.push_pin_rounded,
                            color: palette.warning,
                          ),
                        ),
                        Expanded(
                          child: StatBlock(
                            value: '${state.subjects.length}',
                            label: 'Subjects',
                            icon: Icons.menu_book_rounded,
                            color: palette.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (notes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: EmptyState(
                      icon: Icons.sticky_note_2_rounded,
                      title: _query.isEmpty && _subjectFilter == null
                          ? 'A blank page waiting'
                          : 'No notes found',
                      message: _query.isEmpty && _subjectFilter == null
                          ? 'Capture a thought, a formula or a summary. Notes save automatically on this device.'
                          : 'Try another search or a different subject.',
                      actionLabel: _query.isEmpty && _subjectFilter == null
                          ? 'Write your first note'
                          : null,
                      onAction: _query.isEmpty && _subjectFilter == null
                          ? () => pushNoteEditor(context)
                          : null,
                    ),
                  )
                else ...[
                  if (pinned.isNotEmpty) ...[
                    SectionHeader(
                      title: 'Pinned',
                      subtitle: 'The thoughts you want close.',
                    ),
                    for (final note in pinned)
                      _NoteCard(
                        note: note,
                        state: state,
                        onTap: () => pushNoteEditor(context, note: note),
                        onMenu: () => _menu(note),
                      ),
                  ],
                  SectionHeader(
                    title: pinned.isEmpty ? 'All notes' : 'Everything else',
                    subtitle:
                        '${others.length} ${others.length == 1 ? 'note' : 'notes'}',
                  ),
                  if (others.isEmpty)
                    EmptyState(
                      icon: Icons.push_pin_rounded,
                      title: 'Only pinned notes here',
                      message: 'Unpinned notes will appear in this list.',
                      compact: true,
                    )
                  else
                    for (final note in others)
                      _NoteCard(
                        note: note,
                        state: state,
                        onTap: () => pushNoteEditor(context, note: note),
                        onMenu: () => _menu(note),
                      ),
                ],
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'Word count, pinning and subjects are all local features.',
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 10.8,
                      color: palette.faint,
                    ),
                  ),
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

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.state,
    required this.onTap,
    required this.onMenu,
  });

  final Note note;
  final AppState state;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final subject = state.subjectById(note.subjectId);
    final color = subjectColor(subject?.color ?? 0);
    return StudiqCard(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
      radius: AppRadius.panel,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 5,
            height: 56,
            decoration: BoxDecoration(
              color: note.pinned ? palette.warning : color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(fontSize: 14),
                      ),
                    ),
                    if (note.pinned)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.push_pin_rounded,
                          size: 13,
                          color: palette.warning,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  note.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    fontSize: 11.6,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (subject != null) ...[
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          subject.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            fontSize: 9.8,
                          ),
                        ),
                      ),
                      Text(
                        ' · ',
                        style: context.text.bodySmall?.copyWith(
                          fontSize: 9.8,
                          color: palette.faint,
                        ),
                      ),
                    ],
                    Text(
                      Dates.compactDate(note.updatedAt),
                      style: context.text.bodySmall?.copyWith(fontSize: 9.8),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
