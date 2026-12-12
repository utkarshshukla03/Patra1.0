import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/theme.dart';

/// Patra's standard text field.
///
/// - A visible label above the field (not only a placeholder), a pink focus
///   border, and a red border with [errorText] below when invalid.
/// - Error text stays until the parent clears it; it doesn't time out.
/// - [isPassword] adds a show/hide toggle with a screen-reader label.
/// - Pass [autofillHints] and [textInputAction] so password managers and
///   the keyboard's Next/Done key work.
class AppTextField extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool isPassword;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;

  /// Show "12/300" under the field. Only applies when [maxLength] is set.
  final bool showCounter;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffix,
    this.isPassword = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.maxLength,
    this.showCounter = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
  }) : assert(!isPassword || maxLines == 1,
            'Password fields must be single-line');

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: color, width: width),
        );

    Widget? suffix = widget.suffix;
    if (widget.isPassword) {
      suffix = IconButton(
        tooltip: _obscured ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _obscured = !_obscured),
        icon: Icon(_obscured
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined),
      );
    }

    final field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      obscureText: widget.isPassword && _obscured,
      enableSuggestions: !widget.isPassword,
      autocorrect: !widget.isPassword,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      inputFormatters: widget.inputFormatters,
      maxLength: widget.maxLength,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: context.text.bodyLarge,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: context.text.bodyLarge?.copyWith(color: patra.textTertiary),
        helperText: widget.helperText,
        helperMaxLines: 3,
        helperStyle: context.text.bodySmall,
        errorText: widget.errorText,
        errorMaxLines: 3,
        counterText: widget.showCounter ? null : '',
        prefixIcon: widget.prefixIcon == null
            ? null
            : Icon(widget.prefixIcon, color: patra.textSecondary),
        suffixIcon: suffix,
        filled: true,
        fillColor: widget.enabled
            ? colors.surfaceContainerLow
            : colors.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        border: border(colors.outlineVariant),
        enabledBorder: border(colors.outlineVariant),
        disabledBorder: border(colors.outlineVariant),
        focusedBorder: border(colors.primary, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
      ),
    );

    if (widget.label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The field reads its label from the text above it.
        ExcludeSemantics(
          child: Text(widget.label!, style: context.text.titleSmall),
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(label: widget.label, child: field),
      ],
    );
  }
}
