import 'package:flutter/material.dart';

import '../../core/design.dart';
import '../../core/utils.dart';
import '../../navigation.dart';
import '../../services/companion_engine.dart';
import '../../state/app_state.dart';
import '../../widgets/app_nav.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/atmosphere.dart';
import '../../widgets/owl.dart';
import '../../widgets/quick_add.dart';
import '../home/home_screen.dart';
import '../more/more_screen.dart';
import '../schedule/schedule_screen.dart';
import '../tasks/tasks_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  Future<void> _openQuickAdd() async {
    final key = await showQuickAddSheet(context);
    if (key == null || !mounted) return;
    await handleQuickAdd(context, key);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: Atmosphere(
        child: IndexedStack(
          index: _index,
          children: [
            HomeScreen(onTab: _select, onQuickAdd: _openQuickAdd),
            const ScheduleScreen(),
            const TasksScreen(),
            const MoreScreen(),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: _BottomLayer(
          index: _index,
          onSelect: _select,
          onAdd: _openQuickAdd,
          state: state,
        ),
      ),
    );
  }
}

class _BottomLayer extends StatelessWidget {
  const _BottomLayer({
    required this.index,
    required this.onSelect,
    required this.onAdd,
    required this.state,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ValueListenableBuilder<CompanionMoment?>(
              valueListenable: state.announcement,
              builder: (context, moment, _) {
                return AnimatedSwitcher(
                  duration: AppMotion.normal,
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SizeTransition(
                      sizeFactor: animation,
                      alignment: Alignment.topCenter,
                      child: child,
                    ),
                  ),
                  child: moment == null
                      ? const SizedBox.shrink(key: ValueKey('no-toast'))
                      : Padding(
                          key: ValueKey(
                            '${moment.mood}-${moment.message.hashCode}',
                          ),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: CompanionToast(
                            message: moment.message,
                            moodLabel: moment.mood.label,
                            owl: CompanionOwl(
                              mood: moment.mood,
                              size: 46,
                              animate: false,
                            ),
                            onTap: () => openCompanion(
                              context,
                              onAction: (action) => handleCompanionAction(
                                context,
                                action,
                                onTab: onSelect,
                              ),
                            ),
                            actionLabel: moment.actionLabel,
                            onAction: () => handleCompanionAction(
                              context,
                              moment.action,
                              onTab: onSelect,
                            ),
                          ),
                        ),
                );
              },
            ),
          ),
          ListenableBuilder(
            listenable: state.timer,
            builder: (context, _) {
              final timer = state.timer;
              if (!timer.hasStarted) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ActiveTimerChip(
                    label: Dates.timer(timer.remainingSeconds),
                    running: timer.running,
                    onTap: () => pushStudyTimer(context),
                    onToggle: timer.toggle,
                  ),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: AppBottomNav(index: index, onSelect: onSelect, onAdd: onAdd),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
