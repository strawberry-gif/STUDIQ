import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/design.dart';
import 'controls.dart';
import 'surfaces.dart';

class StudiqField extends StatelessWidget {
  const StudiqField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.icon,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.minLines,
    this.obscure = false,
    this.readOnly = false,
    this.onTap,
    this.suffix,
    this.prefixText,
    this.onChanged,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.sentences,
    this.inputFormatters,
    this.enabled = true,
    this.onFieldSubmitted,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final int? minLines;
  final bool obscure;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;
  final String? prefixText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: CapsLabel(label),
        ),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: obscure ? 1 : maxLines,
          minLines: minLines,
          obscureText: obscure,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          autofocus: autofocus,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          enabled: enabled,
          onFieldSubmitted: onFieldSubmitted,
          style: context.text.bodyLarge?.copyWith(fontSize: 14.5),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: 19, color: context.palette.faint),
            prefixIconConstraints: const BoxConstraints(minWidth: 46),
            suffixIcon: suffix,
            prefixText: prefixText,
            prefixStyle: context.text.bodyLarge?.copyWith(
              color: context.palette.muted,
            ),
            alignLabelWithHint: maxLines > 1,
          ),
        ),
      ],
    );
  }
}

class DropdownOption<T> {
  const DropdownOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

class StudiqDropdown<T> extends StatelessWidget {
  const StudiqDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.icon,
    this.validator,
    this.enabled = true,
    this.includeNull = false,
    this.nullLabel = 'None',
  });

  final String label;
  final T? value;
  final List<DropdownOption<T>> items;
  final ValueChanged<T?> onChanged;
  final String? hint;
  final IconData? icon;
  final String? Function(T?)? validator;
  final bool enabled;
  final bool includeNull;
  final String nullLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final allItems = [
      if (includeNull) DropdownOption<T?>(value: null, label: nullLabel),
      ...items.map((e) => DropdownOption<T?>(value: e.value, label: e.label)),
    ];
    final current = allItems.any((e) => e.value == value) ? value : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: CapsLabel(label),
        ),
        DropdownButtonFormField<T?>(
          initialValue: current,
          isExpanded: true,
          items: allItems
              .map(
                (item) => DropdownMenuItem<T?>(
                  value: item.value,
                  child: Row(
                    children: [
                      if (item.icon != null) ...[
                        Icon(item.icon, size: 18, color: palette.muted),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyLarge?.copyWith(
                            fontSize: 14,
                            color: item.value == null && includeNull
                                ? palette.muted
                                : palette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: enabled ? onChanged : null,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint ?? 'Select',
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: 19, color: palette.faint),
            prefixIconConstraints: const BoxConstraints(minWidth: 46),
          ),
          dropdownColor: palette.surfaceStrong,
          borderRadius: BorderRadius.circular(AppRadius.inner),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: palette.muted),
        ),
      ],
    );
  }
}

class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
    this.placeholder,
    this.trailingIcon = Icons.calendar_month_rounded,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final IconData? icon;
  final String? placeholder;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: CapsLabel(label),
        ),
        Pressable(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.field),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: palette.surfaceMuted.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(AppRadius.field),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 19, color: palette.faint),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    value ?? placeholder ?? 'Select',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge?.copyWith(
                      fontSize: 14.5,
                      color: value == null ? palette.faint : palette.ink,
                    ),
                  ),
                ),
                Icon(trailingIcon, size: 18, color: palette.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SearchInput extends StatelessWidget {
  const SearchInput({
    super.key,
    required this.controller,
    this.hint = 'Search',
    this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 19, color: palette.faint),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: context.text.bodyMedium?.copyWith(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: hint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                hintStyle: context.text.bodyMedium?.copyWith(
                  color: palette.faint,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return GestureDetector(
                onTap: () {
                  controller.clear();
                  onChanged?.call('');
                  onClear?.call();
                },
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: palette.muted,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class ColorSelector extends StatelessWidget {
  const ColorSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < subjectColors.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: subjectColors[i].color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == i
                      ? context.palette.ink
                      : Colors.transparent,
                  width: 2.5,
                ),
                boxShadow: selected == i
                    ? [
                        BoxShadow(
                          color: subjectColors[i].color.withValues(alpha: 0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: selected == i
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 17,
                    )
                  : null,
            ),
          ),
      ],
    );
  }
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
    this.step = 1,
    this.suffix,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surfaceMuted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: Icons.remove_rounded,
            enabled: value > min,
            onTap: () => onChanged((value - step).clamp(min, max)),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 62),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            child: Text(
              suffix == null ? '$value' : '$value $suffix',
              style: context.text.titleMedium?.copyWith(fontSize: 14),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            enabled: value < max,
            onTap: () => onChanged((value + step).clamp(min, max)),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: palette.surfaceStrong,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border),
        ),
        child: Icon(
          icon,
          size: 17,
          color: enabled ? palette.ink : palette.faint,
        ),
      ),
    );
  }
}
