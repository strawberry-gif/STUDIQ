import 'package:flutter/material.dart';

import '../core/design.dart';
import 'controls.dart';
import 'surfaces.dart';

Future<T?> showStudiqSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.34),
    builder: (sheetContext) {
      final palette = sheetContext.palette;
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.92,
          ),
          decoration: BoxDecoration(
            color: palette.surfaceStrong,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: SafeArea(top: false, child: builder(sheetContext)),
        ),
      );
    },
  );
}

class SheetBody extends StatelessWidget {
  const SheetBody({
    super.key,
    required this.child,
    this.footer,
    this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 20),
  });

  final Widget child;
  final Widget? footer;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: padding,
            physics: const ClampingScrollPhysics(),
            child: child,
          ),
        ),
        if (footer != null)
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              16 + MediaQuery.paddingOf(context).bottom * 0.2,
            ),
            decoration: BoxDecoration(
              color: context.palette.surfaceStrong,
              border: Border(top: BorderSide(color: context.palette.border)),
            ),
            child: footer,
          ),
      ],
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  String cancelLabel = 'Cancel',
  bool destructive = true,
  IconData? icon,
}) async {
  final palette = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: palette.surfaceStrong,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.panel),
      ),
      icon: icon == null
          ? null
          : Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: destructive ? palette.dangerSoft : palette.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: destructive ? palette.danger : palette.accent,
              ),
            ),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: context.text.titleLarge,
      ),
      content: Text(
        message,
        textAlign: TextAlign.center,
        style: context.text.bodyMedium?.copyWith(color: palette.muted),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      actions: [
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: cancelLabel,
                onPressed: () => Navigator.of(dialogContext).pop(false),
                height: 46,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: confirmLabel,
                onPressed: () => Navigator.of(dialogContext).pop(true),
                height: 46,
                danger: destructive,
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(milliseconds: 2400),
      margin: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.paddingOf(context).bottom + 100,
      ),
      content: Row(
        children: [
          Icon(icon, color: context.palette.background, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.text.bodyMedium?.copyWith(
                color: context.palette.background,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
      action: action,
    ),
  );
}

Future<TimeOfDay?> pickTime(
  BuildContext context, {
  required TimeOfDay initial,
  String helpText = 'Select time',
}) {
  return showTimePicker(
    context: context,
    initialTime: initial,
    helpText: helpText,
    builder: (context, child) => Theme(
      data: Theme.of(context),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    ),
  );
}

Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  DateTime? firstDate,
  DateTime? lastDate,
  String helpText = 'Select date',
}) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: firstDate ?? DateTime(2000),
    lastDate: lastDate ?? DateTime(2100),
    helpText: helpText,
    builder: (context, child) {
      return Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: DatePickerThemeData(
            backgroundColor: context.palette.surfaceStrong,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.panel),
            ),
            headerBackgroundColor: context.palette.accent,
            headerForegroundColor: Colors.white,
          ),
        ),
        child: child!,
      );
    },
  );
}

class ActionMenuItem {
  const ActionMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.subtitle,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final String? subtitle;
  final bool destructive;
}

Future<void> showActionMenu(
  BuildContext context, {
  required List<ActionMenuItem> items,
  String? title,
}) {
  return showStudiqSheet<void>(
    context: context,
    builder: (sheetContext) => SheetBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: sheetContext.palette.border,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (title != null) ...[
            Text(title, style: sheetContext.text.headlineSmall),
            const SizedBox(height: 12),
          ],
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.inner),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  item.onTap();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      IconTile(
                        icon: item.icon,
                        color: item.destructive
                            ? sheetContext.palette.danger
                            : (item.color ?? sheetContext.palette.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              style: sheetContext.text.titleMedium?.copyWith(
                                color: item.destructive
                                    ? sheetContext.palette.danger
                                    : null,
                              ),
                            ),
                            if (item.subtitle != null)
                              Text(
                                item.subtitle!,
                                style: sheetContext.text.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: sheetContext.palette.faint,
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
