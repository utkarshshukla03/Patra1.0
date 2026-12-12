import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';

class MessageComposer extends StatefulWidget {
  final Function(String content, MessageType type) onSendMessage;
  final Function(String text)? onTextChanged;
  final TextEditingController? controller;

  const MessageComposer({
    super.key,
    required this.onSendMessage,
    this.onTextChanged,
    this.controller,
  });

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  late TextEditingController _textController;
  bool _hasText = false;
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _textController = widget.controller ?? TextEditingController();
    _textController.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    final text = _textController.text;
    // The controller also notifies on cursor/selection moves; ignore those.
    if (text == _lastText) return;
    _lastText = text;

    final hasText = text.trim().isNotEmpty;
    if (hasText != _hasText) {
      setState(() => _hasText = hasText);
    }
    widget.onTextChanged?.call(text);
  }

  void _sendTextMessage() {
    final message = _textController.text.trim();
    if (message.isEmpty) return;
    _textController.clear(); // Clear before sending for better UX
    widget.onSendMessage(message, MessageType.text);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Text input field
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 120),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: TextField(
                  controller: _textController,
                  maxLines: null,
                  maxLength: ChatService.maxMessageLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: TextStyle(color: Colors.grey.shade500),
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => _sendTextMessage(),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Send button
            Semantics(
              button: true,
              label: 'Send message',
              child: GestureDetector(
                onTap: _hasText ? _sendTextMessage : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        _hasText ? Colors.pink.shade500 : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: _hasText
                        ? [
                            BoxShadow(
                              color: Colors.pink.shade200,
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: const Icon(
                    Icons.send_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _textController.removeListener(_onControllerChanged);
    // Only dispose if we created the controller
    if (widget.controller == null) {
      _textController.dispose();
    }
    super.dispose();
  }
}
