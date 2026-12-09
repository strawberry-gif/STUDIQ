import 'package:flutter/material.dart';

import '../core/design.dart';
import 'controls.dart';
import 'dialogs.dart';
import 'surfaces.dart';

class QuickAction {
  const QuickAction({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.description,
  });

  final String key;
  final String label;
  final IconData icon;
  final Color color;
  final String description;
}

const quickActions = <QuickAction>[
  QuickAction(
    key: 'assignment',
    label: 'Assignment',
    icon: Icons.task_alt_rounded,
    color: Color(0xFF6A55D8),
    description: 'Deadlines & to-dos',
  ),
  QuickAction(
    key: 'schedule',
    label: 'Class',
    icon: Icons.calendar_month_rounded,
    color: Color(0xFF2B9C8D),
    description: 'Add to timetable',
  ),
  QuickAction(
    key: 'note',
    label: 'Note',
    icon: Icons.sticky_note_2_rounded,
    color: Color(0xFFC08A2E),
    description: 'Capture a thought',
  ),
  QuickAction(
    key: 'exam',
    label: 'Exam',
    icon: Icons.flag_rounded,
    color: Color(0xFFD9664F),
    description: 'Track preparation',
  ),
  QuickAction(
    key: 'subject',
    label: 'Subject',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF4C7CCB),
    description: 'Build your semester',
  ),
  QuickAction(
    key: 'study',
    label: 'Focus',
    icon: Icons.timer_rounded,
    color: Color(0xFFC25B8E),
    description: 'Start a session',
  ),
];

Future<String?> showQuickAddSheet(BuildContext context) {
  return showStudiqSheet<String>(
    context: context,
    builder: (sheetContext) {
      final palette = sheetContext.palette;
      return SheetBody(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHeader(
              title: 'What’s on your mind?',
              subtitle: 'Everything you add stays on this device.',
              icon: Icons.add_rounded,
            ),
            const SizedBox(height: 20),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.42,
              children: [
                for (final action in quickActions)
                  Pressable(
                    onTap: () => Navigator.of(sheetContext).pop(action.key),
                    borderRadius: BorderRadius.circular(AppRadius.panel),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: action.color.withValues(
                          alpha: palette.isDark ? 0.15 : 0.075,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                        border: Border.all(
                          color: action.color.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: action.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  action.icon,
                                  size: 18,
                                  color: action.color,
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                Icons.north_east_rounded,
                                size: 15,
                                color: palette.faint,
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                action.label,
                                style: context.text.titleMedium?.copyWith(
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                action.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall?.copyWith(
                                  fontSize: 10.8,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Tip: the + button is always one tap away.',
                style: context.text.bodySmall?.copyWith(
                  fontSize: 11,
                  color: palette.faint,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
