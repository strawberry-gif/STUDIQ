import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/design.dart';
import 'controls.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.index,
    required this.onSelect,
    required this.onAdd,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  static const _items = [
    (
      icon: Icons.grid_view_rounded,
      active: Icons.grid_view_rounded,
      label: 'Home',
    ),
    (
      icon: Icons.calendar_today_outlined,
      active: Icons.calendar_month_rounded,
      label: 'Schedule',
    ),
    (
      icon: Icons.checklist_rounded,
      active: Icons.fact_check_rounded,
      label: 'Tasks',
    ),
    (
      icon: Icons.widgets_outlined,
      active: Icons.widgets_rounded,
      label: 'More',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: palette.nav.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(
              alpha: palette.isDark ? 0.38 : 0.16,
            ),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          _NavItem(
            icon: _items[0].icon,
            activeIcon: _items[0].active,
            label: _items[0].label,
            selected: index == 0,
            onTap: () => onSelect(0),
          ),
          _NavItem(
            icon: _items[1].icon,
            activeIcon: _items[1].active,
            label: _items[1].label,
            selected: index == 1,
            onTap: () => onSelect(1),
          ),
          Expanded(
            child: Center(child: _AddButton(onTap: onAdd)),
          ),
          _NavItem(
            icon: _items[2].icon,
            activeIcon: _items[2].active,
            label: _items[2].label,
            selected: index == 2,
            onTap: () => onSelect(2),
          ),
          _NavItem(
            icon: _items[3].icon,
            activeIcon: _items[3].active,
            label: _items[3].label,
            selected: index == 3,
            onTap: () => onSelect(3),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.normal,
                curve: AppMotion.curve,
                width: 36,
                height: 27,
                decoration: BoxDecoration(
                  color: selected ? palette.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  selected ? activeIcon : icon,
                  size: 19,
                  color: selected ? palette.accent : palette.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: context.text.labelSmall?.copyWith(
                  fontSize: 9.8,
                  letterSpacing: 0.1,
                  color: selected ? palette.ink : palette.muted,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Pressable(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(20),
      scale: 0.94,
      semanticLabel: 'Add something new',
      child: Container(
        width: 54,
        height: 50,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [palette.accent, palette.accentDeep],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: palette.accentDeep.withValues(alpha: 0.34),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
      ),
    );
  }
}

class ActiveTimerChip extends StatelessWidget {
  const ActiveTimerChip({
    super.key,
    required this.label,
    required this.running,
    required this.onTap,
    required this.onToggle,
  });

  final String label;
  final bool running;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 8, right: 5),
      decoration: BoxDecoration(
        color: palette.surfaceStrong,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: palette.border),
        boxShadow: context.softShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.timer_rounded,
                    size: 16,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: context.text.labelMedium?.copyWith(
                    fontSize: 12.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onToggle,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 16,
                color: palette.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CompanionToast extends StatelessWidget {
  const CompanionToast({
    super.key,
    required this.message,
    required this.moodLabel,
    required this.owl,
    required this.onTap,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String moodLabel;
  final Widget owl;
  final VoidCallback onTap;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: BoxDecoration(
          color: palette.surfaceStrong,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.accent.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: palette.shadow.withValues(
                alpha: palette.isDark ? 0.42 : 0.18,
              ),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            owl,
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text('Quill', style: context.text.titleSmall),
                      const SizedBox(width: 6),
                      Text(
                        moodLabel.toUpperCase(),
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 8.5,
                          letterSpacing: 0.7,
                          color: palette.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11.8,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onAction,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: palette.accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
