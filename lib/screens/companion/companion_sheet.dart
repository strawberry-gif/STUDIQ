import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../services/companion_engine.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../../widgets/controls.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/owl.dart';
import '../../widgets/surfaces.dart';

Future<void> showCompanionSheet(
  BuildContext context, {
  ValueChanged<CompanionAction>? onAction,
}) {
  return showStudiqSheet<void>(
    context: context,
    builder: (_) => CompanionSheet(onAction: onAction),
  );
}

class CompanionSheet extends StatelessWidget {
  const CompanionSheet({super.key, this.onAction});

  final ValueChanged<CompanionAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final palette = context.palette;
    final moment = state.companionMoment;
    return SheetBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            title: 'Quill',
            subtitle: moment.mood.label,
            icon: Icons.auto_awesome_rounded,
            onClose: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.accentSoft.withValues(alpha: 0.9),
                    palette.surface.withValues(alpha: 0),
                  ],
                ),
              ),
              child: CompanionOwl(
                mood: moment.mood,
                size: 178,
                animate: true,
                onTap: () {
                  state.pokeCompanion();
                  Navigator.of(context).pop();
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Tag(
              label: moment.mood.label,
              color: palette.accent,
              icon: Icons.auto_awesome_rounded,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.accentSoft.withValues(
                alpha: palette.isDark ? 0.5 : 0.55,
              ),
              borderRadius: BorderRadius.circular(AppRadius.panel),
            ),
            child: Text(
              moment.message,
              style: context.text.bodyLarge?.copyWith(
                fontSize: 14,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatBlock(
                  value: Dates.minutesLabel(state.todayStudyMinutes),
                  label: 'Focus today',
                  icon: Icons.timer_rounded,
                ),
              ),
              Expanded(
                child: StatBlock(
                  value: '${state.studyStreak}',
                  label: 'Day streak',
                  icon: Icons.local_fire_department_rounded,
                  color: palette.warning,
                ),
              ),
              Expanded(
                child: StatBlock(
                  value: '${state.pendingTasks.length}',
                  label: 'Open tasks',
                  icon: Icons.task_alt_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('A companion, not a chatbot', style: context.text.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Quill is a hand-drawn study companion who reacts to your real day — classes, deadlines, focus sessions and streaks. Everything he says is generated on your device from your own data. No AI service, no chat logs, no internet.',
            style: context.text.bodySmall?.copyWith(height: 1.55),
          ),
          const SizedBox(height: 18),
          if (moment.actionLabel != null &&
              moment.action != CompanionAction.none)
            PrimaryButton(
              label: moment.actionLabel!,
              icon: Icons.arrow_forward_rounded,
              height: 50,
              onPressed: () {
                Navigator.of(context).pop();
                onAction?.call(moment.action);
              },
            ),
          const SizedBox(height: 9),
          SecondaryButton(
            label: 'Give Quill a nudge',
            icon: Icons.front_hand_rounded,
            height: 48,
            onPressed: () {
              state.pokeCompanion();
              Navigator.of(context).pop();
            },
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Reacts to your day · works fully offline',
              style: context.text.bodySmall?.copyWith(
                fontSize: 10.8,
                color: palette.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
