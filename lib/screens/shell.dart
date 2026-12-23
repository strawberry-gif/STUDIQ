import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../state/pomodoro_controller.dart';
import '../widgets/ui.dart';
import 'focus_screen.dart';
import 'gwa_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'study_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _seenSignal = 0;
  PomodoroController? _pomodoro;

  void _goTo(int index) => setState(() => _index = index);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pomodoro = AppScope.read(context).pomodoro;
    if (_pomodoro != pomodoro) {
      _pomodoro?.removeListener(_onTimer);
      _pomodoro = pomodoro;
      _seenSignal = pomodoro.completionSignal;
      pomodoro.addListener(_onTimer);
    }
  }

  void _onTimer() {
    final p = _pomodoro;
    if (p == null || !mounted) return;
    if (p.completionSignal != _seenSignal) {
      _seenSignal = p.completionSignal;
      final done = p.lastCompleted;
      showMessage(
        context,
        done == PomodoroPhase.focus
            ? 'Focus session complete. Time for a break.'
            : 'Break is over. Ready to focus?',
      );
    }
  }

  @override
  void dispose() {
    _pomodoro?.removeListener(_onTimer);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onGoTo: _goTo),
      StudyScreen(onProfile: () => _goTo(4)),
      FocusScreen(onProfile: () => _goTo(4)),
      GwaScreen(onProfile: () => _goTo(4)),
      const ProfileScreen(),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Backdrop(
        child: Stack(
          children: [
            IndexedStack(index: _index, children: pages),
            FloatingNav(
              index: _index,
              onChanged: _goTo,
              items: const [
                NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
                NavItem(
                  Icons.menu_book_outlined,
                  Icons.menu_book_rounded,
                  'Study',
                ),
                NavItem(Icons.timer_outlined, Icons.timer_rounded, 'Focus'),
                NavItem(
                  Icons.pie_chart_outline_rounded,
                  Icons.pie_chart_rounded,
                  'GWA',
                ),
                NavItem(
                  Icons.person_outline_rounded,
                  Icons.person_rounded,
                  'Profile',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
