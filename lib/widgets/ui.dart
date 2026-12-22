import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../state/app_controller.dart';

const String kOwlAsset = 'assets/images/studiq_owl.webp';

Widget appOwl({double? width, double? height, BoxFit fit = BoxFit.contain}) =>
    Image.asset(kOwlAsset, width: width, height: height, fit: fit);

/// Full-screen prototype backdrop: sky → cream gradient, soft colour glows and
/// a subtle 18px dot grid.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final colors = p.isDark
        ? const [Color(0xFF263563), Color(0xFF111831)]
        : const [Color(0xFFDCEDFB), Color(0xFFFBF8F2)];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: const [0, 0.72],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _BackdropPainter(isDark: p.isDark)),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isDark) {
      final violet = Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFF8B6FD0).withValues(alpha: 0.18),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.96, size.height * 0.08),
                radius: size.width * 0.32,
              ),
            );
      canvas.drawRect(
        Rect.fromCircle(
          center: Offset(size.width * 0.96, size.height * 0.08),
          radius: size.width * 0.32,
        ),
        violet,
      );
      final teal = Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFF2A9D9F).withValues(alpha: 0.15),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(0, size.height * 0.55),
                radius: size.width * 0.4,
              ),
            );
      canvas.drawRect(
        Rect.fromCircle(
          center: Offset(0, size.height * 0.55),
          radius: size.width * 0.4,
        ),
        teal,
      );
    }
    const gap = 18.0;
    final dot = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.16)
          : const Color(0xFF3553A4).withValues(alpha: 0.09);
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.0, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.isDark != isDark;
}

/// Claymorphic card (prototype `.cd`).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin = const EdgeInsets.only(bottom: 14),
    this.onTap,
    this.color,
    this.gradient,
    this.borderColor,
    this.radius = AppRadius.card,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = BorderRadius.circular(radius);
    final decoration = context
        .clayDecoration(
          radius: radius,
          color: color,
          gradient: gradient,
          borderColor: borderColor,
        )
        .copyWith(shape: BoxShape.rectangle);
    final body = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: decoration,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        child: onTap == null
            ? body
            : InkWell(
                borderRadius: r,
                splashColor: p.accent.withValues(alpha: 0.08),
                highlightColor: p.accent.withValues(alpha: 0.04),
                onTap: onTap,
                child: body,
              ),
      ),
    );
  }
}

/// Blue hero card (prototype `.hero`).
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.builder,
    this.padding = const EdgeInsets.all(18),
  });

  final WidgetBuilder builder;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: padding,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      gradient: AppGradients.heroDark,
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF1B2444).withValues(alpha: 0.36),
          blurRadius: 26,
          spreadRadius: -8,
          offset: const Offset(10, 16),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: Builder(builder: builder),
    ),
  );
}

/// Scrollable screen scaffold used by the main tabs.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.actions = const [],
    required this.children,
    this.floating,
    this.onRefresh,
    this.header,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? floating;
  final Future<void> Function()? onRefresh;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final list = ListView(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        96 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        header ?? const SizedBox(height: 12),
        if (eyebrow != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Caption(eyebrow!),
          ),
        Text(title, style: context.text.headlineLarge),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              subtitle!,
              style: context.text.bodyMedium?.copyWith(color: p.muted),
            ),
          ),
        const SizedBox(height: 14),
        ...children,
      ],
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: floating == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 78),
              child: floating,
            ),
      body: SafeArea(
        bottom: false,
        child: onRefresh == null
            ? list
            : RefreshIndicator(onRefresh: onRefresh!, child: list),
      ),
    );
  }
}

/// Round owl badge used in the home/study header.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.isDark
            ? const Color(0xFF253057)
            : const Color(0xFFDCEBFB),
        boxShadow: context.softShadow,
      ),
      child: appOwl(),
    );
  }
}

/// Prototype top header: owl badge, STUDIQ wordmark, bell and avatar.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.onBell,
    this.onProfile,
    this.showBell = true,
    this.showAvatar = true,
  });

  final VoidCallback? onBell;
  final VoidCallback? onProfile;
  final bool showBell;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final name = c.userName.trim();
    final photo = c.profileImagePath;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        math.max(MediaQuery.of(context).padding.top, 12),
        18,
        8,
      ),
      child: Row(
        children: [
          const AppLogo(),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'STUDIQ',
              style: context.text.titleLarge?.copyWith(
                fontSize: 17,
                letterSpacing: 0.4,
              ),
            ),
          ),
          if (showBell)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClayIconButton(
                icon: Icons.notifications_none_rounded,
                tooltip: 'Notifications',
                onTap:
                    onBell ??
                    () => showMessage(context, 'No new notifications'),
              ),
            ),
          if (showAvatar)
            GestureDetector(
              onTap: onProfile,
              child: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFBBA3EE), Color(0xFF8B6FD0)],
                  ),
                  boxShadow: context.softShadow,
                ),
                child: photo != null && photo.isNotEmpty
                    ? Image.file(
                        File(photo),
                        fit: BoxFit.cover,
                        width: 42,
                        height: 42,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Text(
                            name.isEmpty ? 'S' : name[0].toUpperCase(),
                            style: const TextStyle(
                              fontFamily: AppTheme.font,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    : Text(
                        name.isEmpty ? 'S' : name[0].toUpperCase(),
                        style: const TextStyle(
                          fontFamily: AppTheme.font,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Circular clay icon button (prototype `.ib`).
class ClayIconButton extends StatelessWidget {
  const ClayIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.iconSize = 22,
    this.size = 42,
    this.color,
    this.background,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double iconSize;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: background ?? (p.isDark ? p.surfaceStrong : Colors.white),
          border: Border.all(color: p.border),
          boxShadow: p.isDark
              ? context.softShadow
              : [
                  BoxShadow(
                    color: const Color(0xFFCBD3E6),
                    offset: const Offset(0, 4),
                    blurRadius: 0,
                  ),
                  BoxShadow(
                    color: p.shadow.withValues(alpha: 0.12),
                    offset: const Offset(4, 8),
                    blurRadius: 12,
                  ),
                ],
        ),
        child: Icon(icon, size: iconSize, color: color ?? p.ink),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Back-arrow sub header used on inner screens (prototype `.hd` with back).
class SubHeader extends StatelessWidget {
  const SubHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing = const [],
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        math.max(MediaQuery.of(context).padding.top, 12),
        18,
        10,
      ),
      child: Row(
        children: [
          ClayIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            iconSize: 18,
            tooltip: 'Back',
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleLarge?.copyWith(fontSize: 16),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.muted,
                    ),
                  ),
              ],
            ),
          ),
          ...trailing,
        ],
      ),
    );
  }
}

/// Legacy circle button kept for compatibility.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) =>
      ClayIconButton(icon: icon, onTap: onTap, tooltip: tooltip);
}

/// 3D clay button (prototype `.btn` / `.bt`).
enum ClayButtonStyle { primary, ghost, danger, teal }

class ClayButton extends StatefulWidget {
  const ClayButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.style = ClayButtonStyle.primary,
    this.height = 56,
    this.radius = AppRadius.button,
    this.expand = true,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final ClayButtonStyle style;
  final double height;
  final double radius;
  final bool expand;
  final double fontSize;

  @override
  State<ClayButton> createState() => _ClayButtonState();
}

class _ClayButtonState extends State<ClayButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = widget.onTap != null;
    final (
      Gradient? gradient,
      Color bg,
      Color fg,
      Color edge,
    ) = switch (widget.style) {
      ClayButtonStyle.primary => (
        AppGradients.primary,
        Colors.transparent,
        Colors.white,
        const Color(0xFF223878),
      ),
      ClayButtonStyle.teal => (
        AppGradients.teal,
        Colors.transparent,
        Colors.white,
        const Color(0xFF176366),
      ),
      ClayButtonStyle.ghost => (
        null,
        p.isDark ? const Color(0xFF253057) : Colors.white,
        p.ink,
        p.isDark ? const Color(0xFF0C1225) : const Color(0xFFC5CCE0),
      ),
      ClayButtonStyle.danger => (
        null,
        p.isDark ? const Color(0xFF253057) : Colors.white,
        p.danger,
        p.isDark ? const Color(0xFF0C1225) : const Color(0xFFEFB1A6),
      ),
    };
    final radius = BorderRadius.circular(widget.radius);
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onTap!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          width: widget.expand ? double.infinity : null,
          height: widget.height,
          transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient == null ? bg : null,
            borderRadius: radius,
            border:
                widget.style == ClayButtonStyle.ghost ||
                    widget.style == ClayButtonStyle.danger
                ? Border.all(
                    color: p.isDark
                        ? p.border
                        : Colors.white.withValues(alpha: 0.9),
                  )
                : null,
            boxShadow: _down
                ? [
                    BoxShadow(
                      color: edge,
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: edge,
                      offset: const Offset(0, 6),
                      blurRadius: 0,
                    ),
                    BoxShadow(
                      color: p.shadow.withValues(
                        alpha:
                            widget.style == ClayButtonStyle.primary ||
                                widget.style == ClayButtonStyle.teal
                            ? 0.26
                            : 0.14,
                      ),
                      offset: const Offset(6, 14),
                      blurRadius: 18,
                    ),
                  ],
          ),
          child: Stack(
            children: [
              if (gradient != null)
                Positioned(
                  left: 12,
                  right: 12,
                  top: 3,
                  height: widget.height * 0.32,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(40),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.36),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, size: 21, color: fg),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: widget.fontSize,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact text link button (prototype `.lk`).
class ClayLink extends StatelessWidget {
  const ClayLink({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.fontSize = 13,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = color ?? p.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: fontSize + 3, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Caption extends StatelessWidget {
  const Caption(this.text, {super.key, this.color, this.fontSize = 11});

  final String text;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontFamily: AppTheme.font,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: color ?? context.palette.muted,
      ),
    );
  }
}

class PillOption<T> {
  const PillOption(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Segmented pill control (prototype `.sg` / `.chips`).
class PillSegments<T> extends StatelessWidget {
  const PillSegments({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 44,
    this.fontSize = 12,
  });

  final List<PillOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceMuted.withValues(alpha: p.isDark ? 0.7 : 1),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: p.shadow.withValues(alpha: p.isDark ? 0.3 : 0.12),
            offset: const Offset(1, 3),
            blurRadius: 6,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onChanged == null ? null : () => onChanged!(o.value),
                child: AnimatedContainer(
                  duration: AppMotion.fast,
                  height: height,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: o.value == selected
                        ? const Color(0xFF3553A4)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: o.value == selected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF223878),
                              offset: const Offset(0, 4),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (o.icon != null) ...[
                        Icon(
                          o.icon,
                          size: fontSize + 3,
                          color: o.value == selected ? Colors.white : p.muted,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          o.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            color: o.value == selected ? Colors.white : p.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF3553A4) : p.surfaceStrong,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? const Color(0xFF3553A4) : p.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF223878),
                    offset: const Offset(0, 4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: selected ? Colors.white : p.ink),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.font,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating pill navigation with a raised circular Focus button.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.of(context).padding.bottom;
    final focusActive = index == 2 && items.length > 2;
    final focusMuted = const Color(0xFFB4BDE0);
    final focusSelected = const Color(0xFF63D0CC);
    final selectedColor = focusActive
        ? focusSelected
        : (p.isDark ? p.accent : const Color(0xFF3553A4));
    final idleColor = focusActive
        ? focusMuted
        : (p.isDark ? p.muted : const Color(0xFF687096));
    final selectedPill = focusActive
        ? Colors.white.withValues(alpha: 0.12)
        : (p.isDark ? const Color(0xFF2A3A66) : const Color(0xFFDFE8FB));
    Widget tab(int i) {
      final selected = i == index;
      final fg = selected ? selectedColor : idleColor;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.normal,
                curve: AppMotion.curve,
                width: 42,
                height: 28,
                decoration: BoxDecoration(
                  color: selected ? selectedPill : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  selected ? items[i].selectedIcon : items[i].icon,
                  size: 21,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                items[i].label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppTheme.font,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final focusIndex = items.length > 2 ? 2 : -1;
    final focusSelectedState = index == focusIndex;
    return Positioned(
      left: 4,
      right: 4,
      bottom: math.max(8, bottom),
      child: SizedBox(
        height: 98,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              height: 70,
              decoration: BoxDecoration(
                color: focusActive
                    ? const Color(0xE62A3563)
                    : p.nav.withValues(alpha: p.isDark ? 0.9 : 0.86),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: focusActive
                      ? Colors.white.withValues(alpha: 0.10)
                      : p.border,
                ),
                boxShadow: context.navShadow,
              ),
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  if (focusIndex >= 0) ...[
                    tab(0),
                    tab(1),
                    const SizedBox(width: 76),
                    if (items.length > 3) tab(3),
                    if (items.length > 4) tab(4),
                  ] else
                    for (var i = 0; i < items.length; i++) tab(i),
                ],
              ),
            ),
            if (focusIndex >= 0)
              Positioned(
                top: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(focusIndex),
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppGradients.primary,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF223878),
                          offset: const Offset(0, 5),
                          blurRadius: 0,
                        ),
                        BoxShadow(
                          color: p.shadow.withValues(
                            alpha: p.isDark ? 0.62 : 0.28,
                          ),
                          offset: const Offset(4, 10),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          focusSelectedState
                              ? items[focusIndex].selectedIcon
                              : items[focusIndex].icon,
                          size: 24,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          items[focusIndex].label,
                          style: const TextStyle(
                            fontFamily: AppTheme.font,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Section heading (prototype `.hh`).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              text,
              style: context.text.titleLarge?.copyWith(fontSize: 17),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.surfaceMuted.withValues(alpha: p.isDark ? 0.7 : 1),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Icon(icon, color: p.accent, size: 26),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleMedium?.copyWith(fontSize: 13.5),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: p.muted,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            ClayButton(
              label: actionLabel!,
              onTap: onAction,
              expand: false,
              height: 46,
            ),
          ],
        ],
      ),
    );
  }
}

/// Warm cream badge (prototype `.pill`).
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.color, this.background, this.icon});

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final custom = background != null || color != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:
            background ??
            (p.isDark ? const Color(0xFF33415F) : const Color(0xFFFFF0CA)),
        borderRadius: BorderRadius.circular(14),
        boxShadow: custom || p.isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFFE5BD62),
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14,
              color:
                  color ??
                  (p.isDark
                      ? const Color(0xFFFFE2A6)
                      : const Color(0xFF7A5200)),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.font,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color:
                  color ??
                  (p.isDark
                      ? const Color(0xFFFFE2A6)
                      : const Color(0xFF7A5200)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype progress bar (`.bar`).
class SlimProgress extends StatelessWidget {
  const SlimProgress({
    super.key,
    required this.value,
    this.color,
    this.height = 11,
    this.trackColor,
  });

  final double value;
  final Color? color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      padding: const EdgeInsets.all(1.6),
      decoration: BoxDecoration(
        color:
            trackColor ??
            (p.isDark ? const Color(0xFF2A3358) : const Color(0xFFD5DDEC)),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: p.shadow.withValues(alpha: p.isDark ? 0.35 : 0.22),
            offset: const Offset(1, 2),
            blurRadius: 4,
            spreadRadius: -1,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.curve,
            width: math.max(0, constraints.maxWidth * v),
            decoration: BoxDecoration(
              gradient: color == null
                  ? AppGradients.progress
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.lerp(color, Colors.white, 0.28)!,
                        color!,
                        Color.lerp(color, Colors.black, 0.16)!,
                      ],
                    ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.35),
                  offset: const Offset(0, -1.5),
                  blurRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular progress ring (prototype `ring()`).
class RingPainter extends CustomPainter {
  RingPainter({
    required this.progress,
    required this.track,
    required this.color,
    this.stroke = 9,
  });

  final double progress;
  final Color track;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, base);
    final arcRect = Rect.fromCircle(center: center, radius: radius);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF63D0CC),
          Color.lerp(const Color(0xFF2A9D9F), const Color(0xFF22888B), 0.4)!,
        ],
      ).createShader(arcRect);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.progress,
    required this.size,
    this.stroke = 9,
    this.center,
    this.trackColor,
  });

  final double progress;
  final double size;
  final double stroke;
  final Widget? center;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: RingPainter(
          progress: progress,
          stroke: stroke,
          color: p.accent,
          track:
              trackColor ??
              (p.isDark ? const Color(0xFF2A3358) : const Color(0xFFDDE3F0)),
        ),
        child: center == null ? null : Center(child: center),
      ),
    );
  }
}

/// Small inset stat box (prototype `.stat`).
class StatBox extends StatelessWidget {
  const StatBox({
    super.key,
    required this.value,
    required this.label,
    this.valueSize = 18,
    this.align = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final double valueSize;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: p.surfaceMuted.withValues(alpha: p.isDark ? 0.7 : 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleLarge?.copyWith(
              fontSize: valueSize,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: p.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clay toggle (prototype `.sw2`).
class ClaySwitch extends StatelessWidget {
  const ClaySwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 50,
        height: 29,
        decoration: BoxDecoration(
          color: value
              ? (p.isDark ? const Color(0xFF2A9D9F) : const Color(0xFF22888B))
              : (p.isDark ? const Color(0xFF3A4260) : const Color(0xFFCDD6DF)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.all(3),
            width: 23,
            height: 23,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon tile used in rows (prototype `.ic`).
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    this.gradient,
    this.size = 38,
    this.iconSize = 19,
  });

  final IconData icon;
  final Gradient? gradient;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient ?? AppGradients.blue,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow.withValues(alpha: 0.2),
            offset: const Offset(3, 5),
            blurRadius: 8,
          ),
        ],
      ),
      child: Icon(icon, size: iconSize, color: Colors.white),
    );
  }
}

class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _hasData = false;
  int _token = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.of(context);
    _reload();
  }

  Future<void> _reload() async {
    final token = ++_token;
    try {
      final value = await widget.load();
      if (!mounted || token != _token) return;
      setState(() {
        _data = value;
        _hasData = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted || token != _token) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasData) return widget.builder(context, _data as T);
    if (_error != null) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Something went wrong',
        message: 'Your data is safe on this device. $_error',
        actionLabel: 'Try again',
        onAction: _reload,
      );
    }
    return const Padding(
      padding: EdgeInsets.all(40),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

void showMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2200),
      ),
    );
}

/// Clay bottom sheet matching the prototype `.sheet` + `.scrim`.
Future<T?> showClaySheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x7306140F),
    builder: (ctx) {
      final p = ctx.palette;
      return Padding(
        padding: EdgeInsets.only(
          left: 10,
          right: 10,
          bottom: math.max(10, MediaQuery.of(ctx).padding.bottom),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            color: p.isDark ? const Color(0xFF1D2648) : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 60,
                offset: const Offset(0, 26),
              ),
            ],
          ),
          child: SafeArea(top: false, bottom: false, child: builder(ctx)),
        ),
      );
    },
  );
}

/// Bottom-sheet confirmation with Cancel / destructive action.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final result = await showClaySheet<bool>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: ctx.text.titleLarge?.copyWith(fontSize: 16)),
        const SizedBox(height: 6),
        Text(
          message,
          style: ctx.text.bodySmall?.copyWith(
            fontSize: 12,
            color: ctx.palette.muted,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ClayButton(
                label: 'Cancel',
                style: ClayButtonStyle.ghost,
                height: 50,
                onTap: () => Navigator.pop(ctx, false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ClayButton(
                label: confirmLabel,
                style: destructive
                    ? ClayButtonStyle.danger
                    : ClayButtonStyle.primary,
                height: 50,
                onTap: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) => confirmSheet(
  context,
  title: title,
  message: message,
  confirmLabel: confirmLabel,
  destructive: destructive,
);

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String hint = '',
  String confirmLabel = 'Save',
}) {
  final controller = TextEditingController(text: initial);
  return showClaySheet<String>(
    context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ctx.text.titleLarge?.copyWith(fontSize: 16)),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClayButton(
                  label: 'Cancel',
                  style: ClayButtonStyle.ghost,
                  height: 50,
                  onTap: () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClayButton(
                  label: confirmLabel,
                  height: 50,
                  onTap: () => Navigator.pop(ctx, controller.text.trim()),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ).whenComplete(controller.dispose);
}

String formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String relativeDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}
