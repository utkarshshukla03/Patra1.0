import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chat_message.dart';
import '../services/chat_service.dart';
import '../theme/theme.dart';

/// Text box and send button at the bottom of a chat.
///
/// - Grows to five lines, then scrolls.
/// - Shows a character count only near the limit.
/// - On web and desktop, Enter sends and Shift+Enter adds a new line.
class MessageComposer extends StatefulWidget {
  final void Function(String content, MessageType type) onSendMessage;
  final void Function(String text)? onTextChanged;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;

  const MessageComposer({
    super.key,
    required this.onSendMessage,
    this.onTextChanged,
    this.controller,
    this.focusNode,
    this.hintText = 'Message',
  });

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  static const int _maxLength = ChatService.maxMessageLength;

  /// Show the counter from here on.
  static const int _counterFrom = _maxLength - 200;

  late final TextEditingController _textController =
      widget.controller ?? TextEditingController();
  late final FocusNode _focusNode = widget.focusNode ?? FocusNode();
  String _lastText = '';

  bool get _hasText => _textController.text.trim().isNotEmpty;

  bool get _enterSends =>
      kIsWeb ||
      const {TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}
          .contains(defaultTargetPlatform);

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onControllerChanged);
    _focusNode.onKeyEvent = _onKey;
  }

  @override
  void dispose() {
    _textController.removeListener(_onControllerChanged);
    if (widget.controller == null) _textController.dispose();
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final text = _textController.text;
    // The controller also notifies on cursor moves; ignore those.
    if (text == _lastText) return;
    final hadText = _lastText.trim().isNotEmpty;
    final wasCounting = _lastText.length >= _counterFrom;
    _lastText = text;
    // Rebuild when the send button flips or the counter is (or was) shown.
    if (hadText != _hasText || wasCounting || text.length >= _counterFrom) {
      setState(() {});
    }
    widget.onTextChanged?.call(text);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_enterSends || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored; // new line
    }
    _send();
    return KeyEventResult.handled;
  }

  void _send() {
    final message = _textController.text.trim();
    if (message.isEmpty) return;
    _textController.clear();
    widget.onSendMessage(message, MessageType.text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    final length = _textController.text.length;
    final showCounter = length >= _counterFrom;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showCounter)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(
                        right: 56, bottom: AppSpacing.xs),
                    child: Text(
                      '$length/$_maxLength',
                      style: context.text.bodySmall?.copyWith(
                        color: length >= _maxLength
                            ? colors.error
                            : patra.textTertiary,
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: _maxLength,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      style: context.text.bodyLarge,
                      decoration: InputDecoration(
                        hintText: widget.hintText,
                        hintStyle: context.text.bodyLarge
                            ?.copyWith(color: patra.textTertiary),
                        counterText: '',
                        filled: true,
                        fillColor: colors.surfaceContainerLow,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide:
                              BorderSide(color: colors.primary, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: _hasText ? _send : null,
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(AppSizes.minTapTarget),
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      disabledBackgroundColor: colors.surfaceContainerHigh,
                      disabledForegroundColor: patra.textTertiary,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
