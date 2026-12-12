import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../models/user.dart' as UserModel;
import '../resources/auth_method.dart';
import '../services/story_service.dart';
import '../widgets/glassmorphism_loading_dialog.dart';
import '../widgets/story_glass.dart';
import 'story_camera_page.dart';

const _brandPurple = storyPurple;
const _brandBlue = storyBlue;
const _brandGradient = storyGradient;

// Where the delete target sits, measured from the bottom of the canvas.
const double _trashBottom = 28;
const double _trashSize = 68;

class StoryEditPage extends StatefulWidget {
  final String imagePath;
  final bool isFromCamera;

  const StoryEditPage({
    super.key,
    required this.imagePath,
    required this.isFromCamera,
  });

  @override
  State<StoryEditPage> createState() => _StoryEditPageState();
}

class _StoryEditPageState extends State<StoryEditPage> {
  // Everything inside this boundary (photo, caption, stickers) is flattened
  // into the uploaded image, so the story looks exactly as edited.
  final GlobalKey _canvasKey = GlobalKey();
  final TextEditingController _textController = TextEditingController();

  Size _canvasSize = Size.zero;
  bool _isTextMode = false;
  bool _isUploading = false;

  // Caption
  final _Movable _caption = _Movable(position: Offset.zero);
  bool _captionPlaced = false;
  bool _captionBackground = false;
  int _selectedTextColor = 0;

  // Stickers
  final List<_Sticker> _stickers = [];

  // Drawing
  bool _isDrawMode = false;
  final List<_Stroke> _strokes = [];
  final _Repaint _strokeRepaint = _Repaint();
  _Brush _brush = _Brush.pen;
  int _brushColor = 0;
  double _brushWidth = 8;

  // Filters
  int _filterIndex = 0;
  bool _showFilterStrip = false;
  String? _flashLabel;
  Timer? _flashTimer;

  // Drag-to-delete
  _Movable? _dragging;
  bool _overTrash = false;

  // Location
  bool _isLocationEnabled = false;
  bool _isFetchingLocation = false;
  Position? _currentPosition;
  String? _locationName;

  static const List<Color> _textColors = [
    Colors.white,
    Colors.black,
    _brandPurple,
    _brandBlue,
    Color(0xFF00B894),
    Color(0xFFFFB300),
    Color(0xFFFF7675),
    Color(0xFFE91E63),
  ];

  static const List<String> _stickerEmojis = [
    '😀',
    '😃',
    '😄',
    '😁',
    '😆',
    '😅',
    '🤣',
    '😂',
    '🙂',
    '🙃',
    '😉',
    '😊',
    '😇',
    '🥰',
    '😍',
    '🤩',
    '😘',
    '😗',
    '😚',
    '😙',
    '😋',
    '😛',
    '😜',
    '🤪',
    '😝',
    '🤑',
    '🤗',
    '🤭',
    '🤫',
    '🤔',
    '🤐',
    '🤨',
    '😐',
    '😑',
    '😶',
    '😏',
    '😒',
    '🙄',
    '😬',
    '🤥',
    '😔',
    '😪',
    '🤤',
    '😴',
    '😷',
    '🤒',
    '🤕',
    '🤢',
    '🤮',
    '🤧',
    '🥵',
    '🥶',
    '🥴',
    '😵',
    '🤯',
    '🤠',
    '🥳',
    '🥸',
    '😎',
    '🤓',
    '🧐',
    '😕',
    '😟',
    '🙁',
    '❤️',
    '🧡',
    '💛',
    '💚',
    '💙',
    '💜',
    '🖤',
    '🤍',
    '🤎',
    '💔',
    '❣️',
    '💕',
    '💞',
    '💓',
    '💗',
    '💖',
    '💘',
    '💝',
    '💟',
    '☮️',
    '✝️',
    '☪️',
    '🕉️',
    '☸️',
    '✡️',
    '🔯',
    '🕎',
    '☯️',
    '☦️',
    '🛐',
    '⛎',
    '♈',
    '♉',
    '♊',
    '♋',
    '♌',
    '♍',
    '♎',
    '♏',
    '♐',
    '🔥',
    '💯',
    '💢',
    '💨',
    '💫',
    '💦',
    '💤',
    '🌟',
  ];

  bool get _hasCaption => _textController.text.trim().isNotEmpty;

  /// Anything that changes the pixels of the story.
  bool get _hasVisualEdits =>
      _hasCaption ||
      _stickers.isNotEmpty ||
      _strokes.isNotEmpty ||
      _filterIndex != 0;
  bool get _hasEdits => _hasVisualEdits || _isLocationEnabled;
  bool get _isToolMode => _isTextMode || _isDrawMode;

  Color get _captionColor => _textColors[_selectedTextColor];
  Color get _onCaptionColor =>
      _captionColor.computeLuminance() > 0.5 ? Colors.black : Colors.white;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _flash('Swipe for filters', const Duration(milliseconds: 2200)),
    );
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _strokeRepaint.dispose();
    _textController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------------

  Future<bool> _confirmDiscard() async {
    if (!_hasEdits) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Discard edits?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Your text, stickers and location will be lost.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing',
                style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard',
                style: TextStyle(
                    color: Color(0xFFFF7675), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  /// The camera page replaced itself with this one, so go back to a fresh
  /// camera instead of popping (which would land on the page below).
  Future<void> _retakePhoto() async {
    if (!await _confirmDiscard() || !mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const StoryCameraPage()),
    );
  }

  Future<void> _close() async {
    if (!await _confirmDiscard() || !mounted) return;
    Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------------------
  // Editing actions
  // ---------------------------------------------------------------------------

  void _openTextEditor() {
    HapticFeedback.selectionClick();
    setState(() {
      _isTextMode = true;
      _showFilterStrip = false;
    });
  }

  void _closeTextEditor() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isTextMode = false;
      if (_hasCaption && !_captionPlaced) {
        _caption.position =
            Offset(_canvasSize.width / 2, _canvasSize.height * 0.42);
        _caption.scale = 1;
        _captionPlaced = true;
      }
    });
  }

  void _openStickerSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: MediaQuery.sizeOf(sheetContext).height * 0.5,
            color: const Color(0xFF1A1A2E).withValues(alpha: 0.86),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Text(
                      'Stickers',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Ginger',
                        fontSize: 20,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 56,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                      ),
                      itemCount: _stickerEmojis.length,
                      itemBuilder: (context, index) {
                        final emoji = _stickerEmojis[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _addSticker(emoji);
                          },
                          child: Center(
                            child: Text(emoji,
                                style: const TextStyle(fontSize: 32)),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _addSticker(String emoji) {
    // Fan new stickers out slightly so they don't land exactly on each other.
    final nudge = (_stickers.length % 5) * 14.0;
    setState(() {
      _stickers.add(_Sticker(
        emoji: emoji,
        position: Offset(
          _canvasSize.width / 2 + nudge,
          _canvasSize.height / 2 + nudge,
        ),
      ));
    });
  }

  // Drawing ------------------------------------------------------------------

  void _openDrawMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _isDrawMode = true;
      _showFilterStrip = false;
    });
  }

  void _closeDrawMode() => setState(() => _isDrawMode = false);

  void _undoStroke() {
    if (_strokes.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _strokes.removeLast());
  }

  void _startStroke(Offset point) {
    setState(() {
      _strokes.add(_Stroke(
        brush: _brush,
        color: _textColors[_brushColor],
        width: _brushWidth,
        points: [point],
      ));
    });
  }

  void _extendStroke(Offset point) {
    if (_strokes.isEmpty) return;
    _strokes.last.points.add(point);
    _strokeRepaint.notify(); // repaint the strokes only, not the whole page
  }

  // Filters ------------------------------------------------------------------

  void _flash(String label,
      [Duration duration = const Duration(milliseconds: 900)]) {
    if (!mounted) return;
    _flashTimer?.cancel();
    setState(() => _flashLabel = label);
    _flashTimer = Timer(duration, () {
      if (mounted) setState(() => _flashLabel = null);
    });
  }

  void _selectFilter(int index) {
    final next = index % _storyFilters.length;
    if (next == _filterIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _filterIndex = next);
    _flash(_storyFilters[next].name);
  }

  void _onPhotoSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 150) return;
    final step = velocity < 0 ? 1 : -1;
    _selectFilter(_filterIndex + step + _storyFilters.length);
  }

  Future<void> _toggleLocation() async {
    HapticFeedback.selectionClick();
    if (_isLocationEnabled) {
      setState(() {
        _isLocationEnabled = false;
        _currentPosition = null;
        _locationName = null;
      });
      return;
    }
    if (_isFetchingLocation) return;

    final messenger = ScaffoldMessenger.of(context);
    void warn(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));

    setState(() => _isFetchingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        warn('Location services are disabled');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        warn('Location permissions are denied');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        warn('Location permissions are permanently denied');
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _isLocationEnabled = true;
        // Never show raw coordinates; StoryService rounds them (~100 m).
        _locationName = 'Nearby';
      });
    } catch (e) {
      debugPrint('Error getting location: $e');
      warn('Could not get your location');
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Upload
  // ---------------------------------------------------------------------------

  /// The original photo when it wasn't edited, otherwise the photo flattened
  /// together with its filter, drawing, caption and stickers.
  Future<XFile> _storyImageForUpload() async {
    if (!_hasVisualEdits) return XFile(widget.imagePath);

    final boundary =
        _canvasKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final longestSide = math.max(_canvasSize.width, _canvasSize.height);
    final pixelRatio = math.min(
      MediaQuery.devicePixelRatioOf(context),
      2400 / longestSide,
    );
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw StateError('Could not render story image');
    return XFile.fromData(
      data.buffer.asUint8List(),
      name: 'story.png',
      mimeType: 'image/png',
    );
  }

  Future<void> _uploadStory() async {
    if (_isUploading) return;
    if (_isTextMode) _closeTextEditor();

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final dialogNavigator = Navigator.of(context, rootNavigator: true);

    if (auth.FirebaseAuth.instance.currentUser == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('User not authenticated')),
      );
      return;
    }

    setState(() => _isUploading = true);

    final XFile storyImage;
    try {
      // Let the closed text editor repaint before flattening the canvas.
      await WidgetsBinding.instance.endOfFrame;
      storyImage = await _storyImageForUpload();
    } catch (e) {
      debugPrint('Error rendering story: $e');
      if (mounted) setState(() => _isUploading = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not prepare your story. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const GlassmorphismLoadingDialog(),
    );

    try {
      final currentUserData = await AuthMethods().getUserProfile();
      if (currentUserData == null) {
        throw Exception('Failed to get user profile');
      }
      final userModel = UserModel.User.fromMap(currentUserData);

      await StoryService.createStory(
        imageFile: storyImage,
        currentUser: userModel,
        caption: _textController.text.trim(),
        locationName: _isLocationEnabled ? (_locationName ?? '') : '',
        latitude: _isLocationEnabled ? _currentPosition?.latitude : null,
        longitude: _isLocationEnabled ? _currentPosition?.longitude : null,
      );

      dialogNavigator.pop(); // Close loading dialog
      navigator.pop(); // Back to where the camera was opened from
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Story uploaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('Error uploading story: $e');
      dialogNavigator.pop(); // Close loading dialog
      if (mounted) setState(() => _isUploading = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Failed to upload story. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Drag, pinch and drag-to-delete
  // ---------------------------------------------------------------------------

  bool _isOverTrash(Offset globalPoint) {
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return false;
    final local = box.globalToLocal(globalPoint);
    final trashCenter = Offset(
      box.size.width / 2,
      box.size.height - _trashBottom - _trashSize / 2,
    );
    return (local - trashCenter).distance < 56;
  }

  Offset _clampToCanvas(Offset p) => Offset(
        p.dx.clamp(0.0, _canvasSize.width),
        p.dy.clamp(0.0, _canvasSize.height),
      );

  Widget _buildMovable({
    required _Movable item,
    required Widget child,
    required VoidCallback onDelete,
    VoidCallback? onTap,
  }) {
    final shrink = identical(_dragging, item) && _overTrash;
    return Positioned(
      key: ObjectKey(item),
      left: item.position.dx,
      top: item.position.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onScaleStart: (_) => setState(() {
            item.startScale = item.scale;
            _dragging = item;
            _overTrash = false;
          }),
          onScaleUpdate: (details) => setState(() {
            item.position =
                _clampToCanvas(item.position + details.focalPointDelta);
            item.scale = (item.startScale * details.scale).clamp(0.4, 4.0);
            final over = _isOverTrash(details.focalPoint);
            if (over && !_overTrash) HapticFeedback.selectionClick();
            _overTrash = over;
          }),
          onScaleEnd: (_) {
            final delete = _overTrash;
            setState(() {
              _dragging = null;
              _overTrash = false;
              if (delete) onDelete();
            });
            if (delete) HapticFeedback.mediumImpact();
          },
          child: AnimatedScale(
            scale: shrink ? 0.45 : 1,
            duration: const Duration(milliseconds: 140),
            child: AnimatedOpacity(
              opacity: shrink ? 0.6 : 1,
              duration: const Duration(milliseconds: 140),
              child: Transform.scale(scale: item.scale, child: child),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  TextStyle _captionStyle(double fontSize) => TextStyle(
        fontFamily: 'Ginger',
        fontSize: fontSize,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: _captionBackground ? _onCaptionColor : _captionColor,
        shadows: _captionBackground
            ? null
            : const [Shadow(blurRadius: 12, color: Colors.black54)],
      );

  BoxDecoration? get _captionDecoration => _captionBackground
      ? BoxDecoration(
          color: _captionColor,
          borderRadius: BorderRadius.circular(16),
        )
      : null;

  EdgeInsets get _captionPadding => _captionBackground
      ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
      : const EdgeInsets.symmetric(horizontal: 4);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasEdits && !_isToolMode,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isTextMode) {
          _closeTextEditor();
        } else if (_isDrawMode) {
          _closeDrawMode();
        } else {
          _close();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: _buildCanvasArea(),
                        ),
                      ),
                    ),
                    _buildBottomBar(),
                  ],
                ),
              ),
              if (_isTextMode) _buildTextEditor(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCanvasArea() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _canvasSize = constraints.biggest;
        final controlsHidden = _dragging != null || _isDrawMode;
        final filter = _storyFilters[_filterIndex];

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              key: _canvasKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Swipe left/right on the photo to change filter.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragEnd: _onPhotoSwipe,
                    onTap: _showFilterStrip
                        ? () => setState(() => _showFilterStrip = false)
                        : null,
                    child: _filtered(filter, _buildPhoto()),
                  ),
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _StrokesPainter(_strokes, _strokeRepaint),
                    ),
                  ),
                  if (_hasCaption && _captionPlaced && !_isTextMode)
                    _buildMovable(
                      item: _caption,
                      onTap: _openTextEditor,
                      onDelete: () {
                        _textController.clear();
                        _captionPlaced = false;
                      },
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.max(0, _canvasSize.width - 48),
                        ),
                        child: Container(
                          padding: _captionPadding,
                          decoration: _captionDecoration,
                          child: Text(
                            _textController.text.trim(),
                            textAlign: TextAlign.center,
                            style: _captionStyle(28),
                          ),
                        ),
                      ),
                    ),
                  for (final sticker in _stickers)
                    _buildMovable(
                      item: sticker,
                      onDelete: () => _stickers.remove(sticker),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          sticker.emoji,
                          style: const TextStyle(fontSize: 64),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Soft scrims so the controls stay readable on bright photos.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 140,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black45, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 120,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black38, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),

            // Top controls
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: IgnorePointer(
                ignoring: controlsHidden,
                child: AnimatedOpacity(
                  opacity: controlsHidden ? 0 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlassCircleButton(
                        tooltip: 'Close',
                        onTap: _close,
                        child: const Icon(Icons.close_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const Spacer(),
                      _buildToolRail(),
                    ],
                  ),
                ),
              ),
            ),

            // Filter name, shown briefly after a swipe
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _flashLabel == null ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: GlassPill(
                      child: Text(
                        _flashLabel ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'Ginger',
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            if (_isDrawMode) ..._buildDrawOverlay(),

            if (_showFilterStrip && !_isDrawMode)
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                height: 104,
                child: _buildFilterStrip(),
              ),

            // Location tag
            if (_isLocationEnabled &&
                _locationName != null &&
                !_showFilterStrip)
              Positioned(
                left: 14,
                bottom: 16,
                child: IgnorePointer(
                  ignoring: controlsHidden,
                  child: AnimatedOpacity(
                    opacity: controlsHidden ? 0 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: _buildLocationChip(),
                  ),
                ),
              ),

            // Delete target, shown while something is being dragged
            Positioned(
              left: 0,
              right: 0,
              bottom: _trashBottom,
              height: _trashSize,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _dragging != null ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutBack,
                      width: _overTrash ? _trashSize : 52,
                      height: _overTrash ? _trashSize : 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _overTrash
                            ? const Color(0xFFFF7675)
                            : Colors.black.withValues(alpha: 0.45),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: Colors.white, size: 26),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPhoto() {
    Widget error(BuildContext context, Object error, StackTrace? stack) =>
        Container(
          color: const Color(0xFF1A1A2E),
          child: const Center(
            child: Icon(Icons.broken_image_outlined,
                color: Colors.white54, size: 48),
          ),
        );

    return kIsWeb
        ? Image.network(widget.imagePath,
            fit: BoxFit.cover, errorBuilder: error)
        : Image.file(File(widget.imagePath),
            fit: BoxFit.cover, errorBuilder: error);
  }

  Widget _buildToolRail() {
    return Column(
      children: [
        GlassCircleButton(
          tooltip: 'Add text',
          onTap: _openTextEditor,
          child: const Text(
            'Aa',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        GlassCircleButton(
          tooltip: 'Add sticker',
          onTap: _openStickerSheet,
          child: const Icon(Icons.emoji_emotions_outlined,
              color: Colors.white, size: 24),
        ),
        const SizedBox(height: 12),
        GlassCircleButton(
          tooltip: 'Draw',
          active: _strokes.isNotEmpty,
          onTap: _openDrawMode,
          child: const Icon(Icons.brush_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(height: 12),
        GlassCircleButton(
          tooltip: 'Filters',
          active: _showFilterStrip || _filterIndex != 0,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _showFilterStrip = !_showFilterStrip);
          },
          child: const Icon(Icons.auto_awesome_rounded,
              color: Colors.white, size: 22),
        ),
        const SizedBox(height: 12),
        GlassCircleButton(
          tooltip: _isLocationEnabled ? 'Remove location' : 'Add location',
          active: _isLocationEnabled,
          onTap: _toggleLocation,
          child: _isFetchingLocation
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                )
              : Icon(
                  _isLocationEnabled
                      ? Icons.location_on_rounded
                      : Icons.location_on_outlined,
                  color: Colors.white,
                  size: 24,
                ),
        ),
      ],
    );
  }

  Widget _filtered(_StoryFilter filter, Widget child) => filter.matrix == null
      ? child
      : ColorFiltered(
          colorFilter: ColorFilter.matrix(filter.matrix!), child: child);

  Widget _buildFilterStrip() {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: _storyFilters.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        final filter = _storyFilters[index];
        final selected = index == _filterIndex;
        return GestureDetector(
          onTap: () => _selectFilter(index),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: selected ? _brandGradient : null,
                  color: selected ? null : Colors.white.withValues(alpha: 0.25),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11.5),
                  child: SizedBox(
                    width: 56,
                    height: 72,
                    child: _filtered(filter, _buildPhoto()),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                filter.name,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  shadows: const [Shadow(blurRadius: 6, color: Colors.black54)],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildDrawOverlay() {
    return [
      // Captures finger/mouse strokes, in canvas coordinates.
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _startStroke(d.localPosition),
          onPanUpdate: (d) => _extendStroke(d.localPosition),
        ),
      ),

      // Undo · brushes · Done
      Positioned(
        top: 14,
        left: 14,
        right: 14,
        child: Row(
          children: [
            Opacity(
              opacity: _strokes.isEmpty ? 0.4 : 1,
              child: GlassCircleButton(
                tooltip: 'Undo',
                onTap: _undoStroke,
                child: const Icon(Icons.undo_rounded,
                    color: Colors.white, size: 22),
              ),
            ),
            const Spacer(),
            for (final brush in _Brush.values) ...[
              GlassCircleButton(
                tooltip: brush.label,
                active: _brush == brush,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _brush = brush);
                },
                child: Icon(brush.icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 8),
            ],
            const Spacer(),
            TextButton(
              onPressed: _closeDrawMode,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: const StadiumBorder(),
              ),
              child: const Text('Done',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),

      // Brush size
      Positioned(
        left: 4,
        top: 96,
        bottom: 96,
        width: 44,
        child: Column(
          children: [
            Expanded(
              child: RotatedBox(
                quarterTurns: 3,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white30,
                    thumbColor: Colors.white,
                    overlayColor: Colors.white24,
                  ),
                  child: Slider(
                    min: 3,
                    max: 28,
                    value: _brushWidth,
                    onChanged: (v) => setState(() => _brushWidth = v),
                  ),
                ),
              ),
            ),
            Container(
              width: _brushWidth.clamp(6, 28),
              height: _brushWidth.clamp(6, 28),
              decoration: BoxDecoration(
                color: _textColors[_brushColor],
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _buildLocationChip() {
    return GestureDetector(
      onTap: _toggleLocation,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    gradient: _brandGradient,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.location_on_rounded,
                      color: Colors.white, size: 14),
                ),
                const SizedBox(width: 8),
                Text(
                  _locationName!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.close_rounded,
                    color: Colors.white70, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    if (_isDrawMode) {
      return SizedBox(
        height: 80,
        child: Center(
          child: _buildColorPicker(
            selected: _brushColor,
            onSelected: (i) => setState(() => _brushColor = i),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          // Retake
          GestureDetector(
            onTap: _isUploading ? null : _retakePhoto,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.camera_alt_outlined,
                      color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Retake',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Share
          Expanded(
            child: GestureDetector(
              onTap: _isUploading ? null : _uploadStory,
              child: AnimatedOpacity(
                opacity: _isUploading ? 0.6 : 1,
                duration: const Duration(milliseconds: 160),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: _brandGradient,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: _brandPurple.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Share to story',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded,
                          color: Colors.white, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextEditor() {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Positioned.fill(
      child: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _closeTextEditor,
            child: Container(
              color: Colors.black.withValues(alpha: 0.55),
              padding: EdgeInsets.only(bottom: keyboard),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      child: Row(
                        children: [
                          GlassCircleButton(
                            tooltip: _captionBackground
                                ? 'Remove text background'
                                : 'Add text background',
                            active: _captionBackground,
                            onTap: () => setState(
                                () => _captionBackground = !_captionBackground),
                            child: const Icon(Icons.format_color_fill_rounded,
                                color: Colors.white, size: 22),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _closeTextEditor,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              shape: const StadiumBorder(),
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.14),
                            ),
                            child: const Text(
                              'Done',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: GestureDetector(
                            // Taps on the text itself shouldn't close the editor.
                            onTap: () {},
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: _captionPadding,
                              decoration:
                                  _captionDecoration ?? const BoxDecoration(),
                              child: IntrinsicWidth(
                                child: TextField(
                                  controller: _textController,
                                  autofocus: true,
                                  textAlign: TextAlign.center,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  maxLines: null,
                                  maxLength: 200,
                                  cursorColor: _captionBackground
                                      ? _onCaptionColor
                                      : _captionColor,
                                  style: _captionStyle(30),
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration.collapsed(
                                    hintText: 'Say something…',
                                    hintStyle: _captionStyle(30).copyWith(
                                      color: Colors.white38,
                                      shadows: const [],
                                    ),
                                  ).copyWith(counterText: ''),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _buildColorPicker(
                      selected: _selectedTextColor,
                      onSelected: (i) => setState(() => _selectedTextColor = i),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildColorPicker({
    required int selected,
    required ValueChanged<int> onSelected,
  }) {
    return SizedBox(
      height: 44,
      child: Center(
        child: ListView.separated(
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _textColors.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final isSelected = index == selected;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(index);
              },
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: isSelected ? 34 : 26,
                  height: isSelected ? 34 : 26,
                  decoration: BoxDecoration(
                    color: _textColors[index],
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: isSelected ? 3 : 1.5,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: _textColors[index].withValues(alpha: 0.6),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Something on the story that can be dragged, pinched and deleted.
class _Movable {
  _Movable({required this.position});

  /// Centre of the item, in canvas coordinates.
  Offset position;
  double scale = 1;
  double startScale = 1;
}

class _Sticker extends _Movable {
  _Sticker({required this.emoji, required super.position});

  final String emoji;
}

// -----------------------------------------------------------------------------
// Drawing
// -----------------------------------------------------------------------------

enum _Brush {
  pen('Pen', Icons.edit_rounded),
  marker('Highlighter', Icons.border_color_rounded),
  neon('Neon', Icons.flare_rounded);

  const _Brush(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _Stroke {
  _Stroke({
    required this.brush,
    required this.color,
    required this.width,
    required this.points,
  });

  final _Brush brush;
  final Color color;
  final double width;
  final List<Offset> points;
}

/// Lets a stroke repaint while the finger moves without rebuilding the page.
class _Repaint extends ChangeNotifier {
  void notify() => notifyListeners();
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes, Listenable repaint) : super(repaint: repaint);

  final List<_Stroke> strokes;

  static Paint _line(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = width
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A smooth curve through the points (midpoint quadratic smoothing).
  static Path _path(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      // A tap: a tiny segment so the round cap draws a dot.
      return path..lineTo(points.first.dx + 0.01, points.first.dy);
    }
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final mid = (prev + points[i]) / 2;
      path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    return path..lineTo(points.last.dx, points.last.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final path = _path(stroke.points);
      switch (stroke.brush) {
        case _Brush.pen:
          canvas.drawPath(path, _line(stroke.color, stroke.width));
        case _Brush.marker:
          canvas.drawPath(
            path,
            _line(stroke.color.withValues(alpha: 0.45), stroke.width * 2.2)
              ..strokeCap = StrokeCap.square,
          );
        case _Brush.neon:
          canvas.drawPath(
            path,
            _line(stroke.color, stroke.width * 1.8)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke.width),
          );
          canvas.drawPath(path, _line(Colors.white, stroke.width * 0.55));
      }
    }
  }

  @override
  bool shouldRepaint(_StrokesPainter oldDelegate) => true;
}

// -----------------------------------------------------------------------------
// Filters
// -----------------------------------------------------------------------------

class _StoryFilter {
  const _StoryFilter(this.name, this.matrix);

  final String name;
  final List<double>? matrix; // 5x4 colour matrix; null = untouched photo
}

/// Colour matrix for saturation, then contrast, brightness and an RGB tint.
List<double> _colorMatrix({
  double saturation = 1,
  double contrast = 1,
  double brightness = 0,
  double r = 0,
  double g = 0,
  double b = 0,
}) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final s = saturation, c = contrast;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  final base = 128 * (1 - c) + brightness;
  return [
    c * (sr + s), c * sg, c * sb, 0, base + r, //
    c * sr, c * (sg + s), c * sb, 0, base + g, //
    c * sr, c * sg, c * (sb + s), 0, base + b, //
    0, 0, 0, 1, 0,
  ];
}

final List<_StoryFilter> _storyFilters = [
  const _StoryFilter('Original', null),
  _StoryFilter('Vivid', _colorMatrix(saturation: 1.4, contrast: 1.1)),
  _StoryFilter('Warm', _colorMatrix(saturation: 1.1, r: 18, b: -18)),
  _StoryFilter('Cool', _colorMatrix(saturation: 1.05, r: -14, b: 20)),
  _StoryFilter('Golden',
      _colorMatrix(saturation: 1.2, contrast: 1.05, r: 22, g: 10, b: -24)),
  _StoryFilter('Rosé', _colorMatrix(saturation: 1.1, r: 20, g: -6, b: 10)),
  _StoryFilter(
      'Fade', _colorMatrix(saturation: 0.75, contrast: 0.85, brightness: 18)),
  _StoryFilter('Mono', _colorMatrix(saturation: 0, contrast: 1.1)),
  _StoryFilter(
      'Noir', _colorMatrix(saturation: 0, contrast: 1.45, brightness: -10)),
];
