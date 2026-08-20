import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/chat_message.dart';
import '../services/cloudinary_service.dart';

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
  final CloudinaryService _cloudinaryService = CloudinaryService();
  bool _isRecording = false;
  bool _hasText = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    _textController = widget.controller ?? TextEditingController();
    _textController.addListener(() {
      setState(() {
        _hasText = _textController.text.trim().isNotEmpty;
      });
      // Call the text changed callback if provided
      widget.onTextChanged?.call(_textController.text);
    });
  }

  void _sendTextMessage() {
    if (_textController.text.trim().isNotEmpty) {
      final message = _textController.text.trim();
      _textController.clear(); // Clear before sending for better UX
      widget.onSendMessage(message, MessageType.text);
    }
  }

  Future<void> _sendImageMessage() async {
    if (_isUploadingImage) return;

    final ImagePicker picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;

      setState(() {
        _isUploadingImage = true;
      });

      // Show instant uploading toast/snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                SizedBox(width: 12),
                Text('Uploading image...'),
              ],
            ),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      final String? imageUrl = await _cloudinaryService.uploadImageFromXFile(image);

      if (imageUrl != null) {
        widget.onSendMessage(imageUrl, MessageType.image);
      } else {
        throw Exception('Cloudinary upload returned null URL');
      }
    } catch (e) {
      print('❌ Error picking or uploading image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Failed to upload image: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }

  void _toggleVoiceRecording() {
    setState(() {
      _isRecording = !_isRecording;
    });

    if (_isRecording) {
      // Mock start recording
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🎤 Recording... (mock)')),
      );
    } else {
      // Mock send voice message
      widget.onSendMessage('Voice message (0:32)', MessageType.voice);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice message sent! (mock)')),
      );
    }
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
            // Image button
            _isUploadingImage
                ? Container(
                    padding: const EdgeInsets.all(10),
                    width: 44,
                    height: 44,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.pink,
                    ),
                  )
                : GestureDetector(
                    onTap: _sendImageMessage,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Icon(
                        Icons.image_outlined,
                        color: Colors.grey.shade600,
                        size: 20,
                      ),
                    ),
                  ),

            const SizedBox(width: 12),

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
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: TextStyle(color: Colors.grey.shade500),
                    border: InputBorder.none,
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

            // Send/Voice button
            GestureDetector(
              onTap: _hasText ? _sendTextMessage : _toggleVoiceRecording,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _hasText || _isRecording
                      ? Colors.pink.shade500
                      : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: _hasText || _isRecording
                      ? [
                          BoxShadow(
                            color: Colors.pink.shade200,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    _hasText
                        ? Icons.send_rounded
                        : _isRecording
                            ? Icons.stop
                            : Icons.mic_outlined,
                    color: Colors.white,
                    size: 20,
                    key: ValueKey(_hasText
                        ? 'send'
                        : _isRecording
                            ? 'stop'
                            : 'mic'),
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
    // Only dispose if we created the controller
    if (widget.controller == null) {
      _textController.dispose();
    }
    super.dispose();
  }
}
