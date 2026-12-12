import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/story_glass.dart';
import 'story_edit_page.dart';

enum _CameraStatus { loading, ready, error }

class StoryCameraPage extends StatefulWidget {
  const StoryCameraPage({super.key});

  @override
  State<StoryCameraPage> createState() => _StoryCameraPageState();
}

class _StoryCameraPageState extends State<StoryCameraPage>
    with WidgetsBindingObserver {
  final ImagePicker _picker = ImagePicker();

  CameraController? _controller;
  List<CameraDescription>? _cameras;
  CameraDescription? _camera;
  _CameraStatus _status = _CameraStatus.loading;
  String _errorMessage = '';

  // Capture options
  FlashMode _flashMode = FlashMode.off;
  int _timerSeconds = 0; // 0, 3 or 10
  bool _showGrid = false;

  // Capture state
  bool _isCapturing = false;
  bool _shutterPressed = false;
  bool _shutterFlash = false;
  int? _countdown;
  Timer? _countdownTimer;
  double _flipTurns = 0;

  // Zoom
  double _minZoom = 1;
  double _maxZoom = 1;
  double _zoom = 1;
  double _baseZoom = 1;
  bool _isZooming = false;

  // Tap to focus
  Offset? _focusPoint;
  Timer? _focusTimer;

  bool get _isFront => _camera?.lensDirection == CameraLensDirection.front;
  bool get _isReady =>
      _status == _CameraStatus.ready &&
      (_controller?.value.isInitialized ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _focusTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Browsers keep the stream across focus changes; only release the camera
    // on mobile, where other apps need it while we're in the background.
    if (kIsWeb) return;
    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null) return;
      _cancelCountdown();
      setState(() {
        _controller = null;
        _status = _CameraStatus.loading;
      });
      controller.dispose();
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        _status != _CameraStatus.error) {
      _startCamera(_camera);
    }
  }

  // ---------------------------------------------------------------------------
  // Camera setup
  // ---------------------------------------------------------------------------

  CameraDescription _preferredCamera(List<CameraDescription> cameras) {
    // Phones open on the back camera; laptops usually only have a front one.
    return cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
  }

  Future<void> _startCamera([CameraDescription? camera]) async {
    final old = _controller;
    // Skipped on the first start, which runs from initState (no setState yet).
    if (old != null || _status != _CameraStatus.loading) {
      setState(() {
        _controller = null;
        _status = _CameraStatus.loading;
      });
    }
    await old?.dispose();

    try {
      final cameras = _cameras ??= await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('NoCamera', 'No camera found on this device.');
      }
      final description = camera ?? _preferredCamera(cameras);
      final controller = CameraController(
        description,
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      var minZoom = 1.0, maxZoom = 1.0;
      try {
        minZoom = await controller.getMinZoomLevel();
        maxZoom = await controller.getMaxZoomLevel();
      } catch (_) {
        // Zoom isn't supported everywhere (most browsers).
      }

      final front = description.lensDirection == CameraLensDirection.front;
      try {
        await controller.setFlashMode(front ? FlashMode.off : _flashMode);
      } catch (_) {}

      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _camera = description;
        _minZoom = minZoom;
        _maxZoom = maxZoom;
        _zoom = minZoom;
        _status = _CameraStatus.ready;
      });
    } on CameraException catch (e) {
      debugPrint('Camera error: ${e.code} ${e.description}');
      _showError(_cameraErrorMessage(e));
    } catch (e) {
      debugPrint('Camera error: $e');
      _showError('Could not start the camera.');
    }
  }

  String _cameraErrorMessage(CameraException e) {
    switch (e.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
      case 'cameraPermission':
      case 'permissionDenied':
        return 'Patra needs camera access to take a story. '
            'Allow it in your settings, or pick a photo instead.';
      case 'NoCamera':
      case 'cameraNotFound':
        return 'No camera was found. You can still pick a photo.';
      default:
        return 'Could not start the camera.';
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _status = _CameraStatus.error;
      _errorMessage = message;
    });
  }

  // ---------------------------------------------------------------------------
  // Controls
  // ---------------------------------------------------------------------------

  Future<void> _switchCamera() async {
    final cameras = _cameras;
    if (cameras == null || cameras.length < 2 || _isCapturing) return;
    HapticFeedback.selectionClick();
    _cancelCountdown();

    final current = _camera;
    final other = cameras.firstWhere(
      (c) => c.lensDirection != current?.lensDirection,
      orElse: () => cameras[
          (cameras.indexOf(current ?? cameras.first) + 1) % cameras.length],
    );
    setState(() => _flipTurns += 0.5);
    await _startCamera(other);
  }

  Future<void> _cycleFlash() async {
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      _ => FlashMode.off,
    };
    HapticFeedback.selectionClick();
    try {
      await _controller?.setFlashMode(next);
      if (mounted) setState(() => _flashMode = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Flash isn\'t available on this camera')),
      );
    }
  }

  void _cycleTimer() {
    HapticFeedback.selectionClick();
    setState(() {
      _timerSeconds = switch (_timerSeconds) { 0 => 3, 3 => 10, _ => 0 };
    });
  }

  Future<void> _focusAt(Offset localPosition, Size previewSize) async {
    final controller = _controller;
    if (!_isReady || controller == null || kIsWeb) return;

    setState(() => _focusPoint = localPosition);
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _focusPoint = null);
    });

    final point = Offset(
      (localPosition.dx / previewSize.width).clamp(0.0, 1.0),
      (localPosition.dy / previewSize.height).clamp(0.0, 1.0),
    );
    try {
      if (controller.value.focusPointSupported) {
        await controller.setFocusPoint(point);
      }
      if (controller.value.exposurePointSupported) {
        await controller.setExposurePoint(point);
      }
    } catch (_) {}
  }

  void _onZoomStart(ScaleStartDetails details) {
    _baseZoom = _zoom;
  }

  void _onZoomUpdate(ScaleUpdateDetails details) {
    final controller = _controller;
    if (details.pointerCount < 2 ||
        controller == null ||
        _maxZoom <= _minZoom) {
      return;
    }
    final zoom = (_baseZoom * details.scale).clamp(_minZoom, _maxZoom);
    if ((zoom - _zoom).abs() < 0.01) return;
    setState(() {
      _zoom = zoom;
      _isZooming = true;
    });
    controller.setZoomLevel(zoom).catchError((_) {});
  }

  void _onZoomEnd(ScaleEndDetails details) {
    if (_isZooming) setState(() => _isZooming = false);
  }

  // ---------------------------------------------------------------------------
  // Capture
  // ---------------------------------------------------------------------------

  void _onShutterTap() {
    if (_countdown != null) {
      _cancelCountdown();
      return;
    }
    if (!_isReady || _isCapturing) return;

    if (_timerSeconds == 0) {
      _capture();
      return;
    }

    HapticFeedback.selectionClick();
    setState(() => _countdown = _timerSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final next = (_countdown ?? 1) - 1;
      if (next <= 0) {
        timer.cancel();
        setState(() => _countdown = null);
        _capture();
      } else {
        HapticFeedback.selectionClick();
        setState(() => _countdown = next);
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (_countdown != null && mounted) setState(() => _countdown = null);
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _isCapturing = true;
      _shutterFlash = true;
    });
    Future.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _shutterFlash = false);
    });

    try {
      final photo = await controller.takePicture();
      if (!mounted) return;
      _openEditor(photo.path, fromCamera: true);
    } catch (e) {
      debugPrint('Error taking picture: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not take the photo. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    _cancelCountdown();
    try {
      final image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null && mounted) {
        _openEditor(image.path, fromCamera: false);
      }
    } catch (e) {
      debugPrint('Error picking from gallery: $e');
    }
  }

  void _openEditor(String path, {required bool fromCamera}) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
            StoryEditPage(imagePath: path, isFromCamera: fromCamera),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: _buildViewfinder(),
                  ),
                ),
              ),
              _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewfinder() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final counting = _countdown != null;

        return Stack(
          fit: StackFit.expand,
          children: [
            Container(color: const Color(0xFF111118)),

            if (_isReady)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _focusAt(d.localPosition, size),
                onScaleStart: _onZoomStart,
                onScaleUpdate: _onZoomUpdate,
                onScaleEnd: _onZoomEnd,
                child: _buildPreview(_controller!),
              )
            else if (_status == _CameraStatus.loading)
              const Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation(Colors.white70),
                  ),
                ),
              )
            else
              _buildError(),

            if (_showGrid && _isReady)
              const IgnorePointer(child: CustomPaint(painter: _GridPainter())),

            // Soft scrim behind the top controls.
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

            // Focus ring
            if (_focusPoint != null)
              Positioned(
                left: _focusPoint!.dx - 36,
                top: _focusPoint!.dy - 36,
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_focusPoint),
                    tween: Tween(begin: 1.4, end: 1),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
              ),

            // Countdown
            if (counting)
              IgnorePointer(
                child: Container(
                  color: Colors.black26,
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: Tween(begin: 1.6, end: 1.0).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Text(
                      '$_countdown',
                      key: ValueKey(_countdown),
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'Ginger',
                        fontSize: 120,
                        shadows: [
                          Shadow(blurRadius: 24, color: Colors.black54)
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Zoom level while pinching
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _isZooming ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: GlassPill(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      child: Text(
                        '${_zoom.toStringAsFixed(1)}×',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassCircleButton(
                    tooltip: 'Close',
                    onTap: () => Navigator.pop(context),
                    child: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const Spacer(),
                  if (_isReady)
                    AnimatedOpacity(
                      opacity: counting ? 0 : 1,
                      duration: const Duration(milliseconds: 160),
                      child: IgnorePointer(
                        ignoring: counting,
                        child: _buildToolRail(),
                      ),
                    ),
                ],
              ),
            ),

            // Shutter flash
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _shutterFlash ? 0.85 : 0,
                duration: Duration(milliseconds: _shutterFlash ? 40 : 220),
                child: Container(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Fills the viewfinder like a cover image instead of letterboxing.
  Widget _buildPreview(CameraController controller) {
    final value = controller.value;
    final orientation =
        value.lockedCaptureOrientation ?? value.deviceOrientation;
    final landscape = orientation == DeviceOrientation.landscapeLeft ||
        orientation == DeviceOrientation.landscapeRight;
    final aspect = landscape ? value.aspectRatio : 1 / value.aspectRatio;

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: 1000 * aspect,
          height: 1000,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildToolRail() {
    final flashIcon = switch (_flashMode) {
      FlashMode.auto => Icons.flash_auto_rounded,
      FlashMode.always || FlashMode.torch => Icons.flash_on_rounded,
      _ => Icons.flash_off_rounded,
    };
    final flashLabel = switch (_flashMode) {
      FlashMode.auto => 'Flash: auto',
      FlashMode.always || FlashMode.torch => 'Flash: on',
      _ => 'Flash: off',
    };

    return Column(
      children: [
        if (!_isFront) ...[
          GlassCircleButton(
            tooltip: flashLabel,
            active: _flashMode != FlashMode.off,
            onTap: _cycleFlash,
            child: Icon(flashIcon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 12),
        ],
        GlassCircleButton(
          tooltip:
              _timerSeconds == 0 ? 'Timer: off' : 'Timer: ${_timerSeconds}s',
          active: _timerSeconds != 0,
          onTap: _cycleTimer,
          child: _timerSeconds == 0
              ? const Icon(Icons.timer_outlined, color: Colors.white, size: 22)
              : Text(
                  '${_timerSeconds}s',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        const SizedBox(height: 12),
        GlassCircleButton(
          tooltip: _showGrid ? 'Hide grid' : 'Show grid',
          active: _showGrid,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _showGrid = !_showGrid);
          },
          child:
              const Icon(Icons.grid_3x3_rounded, color: Colors.white, size: 22),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
              child: const Icon(Icons.no_photography_outlined,
                  color: Colors.white70, size: 34),
            ),
            const SizedBox(height: 18),
            const Text(
              'Camera unavailable',
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Ginger',
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => _startCamera(_camera),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Try again',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _pickFromGallery,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: storyGradient,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      'Choose a photo',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final canFlip = (_cameras?.length ?? 0) > 1 && _countdown == null;

    return SizedBox(
      height: 124,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Gallery
          Tooltip(
            message: 'Choose from gallery',
            child: GestureDetector(
              onTap: _pickFromGallery,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                ),
                child: const Icon(Icons.photo_library_outlined,
                    color: Colors.white, size: 24),
              ),
            ),
          ),

          _buildShutter(),

          // Flip camera
          Opacity(
            opacity: canFlip ? 1 : 0.35,
            child: GlassCircleButton(
              tooltip: 'Switch camera',
              size: 52,
              onTap: canFlip ? _switchCamera : null,
              child: AnimatedRotation(
                turns: _flipTurns,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                child: const Icon(Icons.flip_camera_ios_outlined,
                    color: Colors.white, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShutter() {
    final counting = _countdown != null;
    final enabled = _isReady && !_isCapturing;

    return Semantics(
      button: true,
      label: counting ? 'Cancel timer' : 'Take photo',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _shutterPressed = true),
        onTapUp: (_) => setState(() => _shutterPressed = false),
        onTapCancel: () => setState(() => _shutterPressed = false),
        onTap: _onShutterTap,
        child: AnimatedOpacity(
          opacity: enabled || counting ? 1 : 0.5,
          duration: const Duration(milliseconds: 160),
          child: Container(
            width: 86,
            height: 86,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: storyGradient,
              boxShadow: [
                BoxShadow(
                  color: storyPurple.withValues(alpha: 0.5),
                  blurRadius: 22,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
              ),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: counting ? 30 : (_shutterPressed ? 56 : 66),
                  height: counting ? 30 : (_shutterPressed ? 56 : 66),
                  decoration: BoxDecoration(
                    color: counting ? const Color(0xFFFF7675) : Colors.white,
                    borderRadius: BorderRadius.circular(counting ? 8 : 40),
                  ),
                  child: _isCapturing
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation(storyPurple),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rule-of-thirds guide.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}
