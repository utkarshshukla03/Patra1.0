import 'package:flutter/material.dart';

import '../../theme/theme.dart';

/// Selectable chip for single or multiple choice: gender, "looking for",
/// interests.
///
/// Selected chips use dark text on soft pink (10:1) rather than white on a
/// pastel. Screen readers hear "selected". The touch target is at least 48px.
class AppSelectableChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  const AppSelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.onPrimaryContainer : colors.onSurface;

    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: selected && icon == null,
      checkmarkColor: fg,
      avatar: icon == null ? null : Icon(icon, size: 18, color: fg),
      labelStyle: context.text.labelLarge?.copyWith(color: fg),
      backgroundColor: colors.surface,
      selectedColor: colors.primaryContainer,
      disabledColor: colors.surfaceContainerHigh,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

/// Read-only tag, such as an interest on a profile. On a photo, set [onPhoto].
class AppTag extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool onPhoto;

  const AppTag({
    super.key,
    required this.label,
    this.icon,
    this.onPhoto = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = onPhoto ? Colors.white : colors.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: onPhoto
            ? Colors.black.withValues(alpha: 0.35)
            : colors.surfaceContainerLow,
        borderRadius: AppRadius.pillAll,
        border: Border.all(
          color: onPhoto
              ? Colors.white.withValues(alpha: 0.35)
              : colors.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
