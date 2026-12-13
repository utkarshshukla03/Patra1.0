import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/qr_share_service.dart';
import '../theme/theme.dart';
import '../widgets/story_glass.dart';

/// Builds the camera preview and calls `onCode` with each code it reads.
typedef ScannerPreviewBuilder = Widget Function(
    BuildContext context, ValueChanged<String> onCode);

/// Full-screen camera that scans someone's Patra code.
///
/// Pops the first Patra code it reads (`patra_user:<uid>`). Other QR codes
/// show a hint and scanning carries on. Back pops null.
///
/// [previewBuilder] replaces the camera, for tests.
class QrScannerPage extends StatefulWidget {
  final ScannerPreviewBuilder? previewBuilder;

  const QrScannerPage({super.key, this.previewBuilder});

  /// Opens the scanner and returns the Patra code it read, or null.
  static Future<String?> open(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
  }

  /// Whether [raw] is a Patra profile code.
  static bool isPatraCode(String? raw) {
    if (raw == null || !raw.startsWith(QRShareService.qrPrefix)) return false;
    return raw.substring(QRShareService.qrPrefix.length).trim().isNotEmpty;
  }

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  MobileScannerController? _controller;
  bool _done = false;
  bool _pickingPhoto = false;
  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    if (widget.previewBuilder == null) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _onCode(String raw) {
    if (_done || !mounted) return;
    if (QrScannerPage.isPatraCode(raw)) {
      _done = true;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(raw.trim());
      return;
    }
    _showHint('That isn\'t a Patra code. Try another one.');
  }

  void _showHint(String text) {
    _hintTimer?.cancel();
    setState(() => _hint = text);
    _hintTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  /// Reads a code from a screenshot or photo instead of the camera.
  Future<void> _scanPhoto() async {
    final controller = _controller;
    if (controller == null || _pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final capture = await controller.analyzeImage(
        file.path,
        formats: const [BarcodeFormat.qrCode],
      );
      if (!mounted) return;
      final raw = capture?.barcodes
          .map((b) => b.rawValue)
          .whereType<String>()
          .firstOrNull;
      if (raw == null) {
        _showHint('No QR code found in that photo.');
      } else {
        _onCode(raw);
      }
    } catch (_) {
      if (mounted) _showHint('Couldn\'t read that photo. Try another one.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Widget _preview(BuildContext context) {
    final builder = widget.previewBuilder;
    if (builder != null) return builder(context, _onCode);
    return MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          final raw = barcode.rawValue;
          if (raw != null) {
            _onCode(raw);
            return;
          }
        }
      },
      errorBuilder: (context, error) => _ScannerError(error: error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: storyCanvas,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Scan a Patra code'),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      body: controller == null
          ? _body(context, null)
          : ValueListenableBuilder<MobileScannerState>(
              valueListenable: controller,
              builder: (context, state, _) => _body(context, state),
            ),
    );
  }

  Widget _body(BuildContext context, MobileScannerState? state) {
    final controller = _controller;
    // While the camera can't start, show only its error message.
    final cameraFailed = state?.error != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = (constraints.biggest.shortestSide * 0.7)
            .clamp(180.0, 300.0)
            .toDouble();
        final window = Rect.fromCenter(
          center: constraints.biggest.center(Offset.zero) - const Offset(0, 40),
          width: side,
          height: side,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            _preview(context),
            if (!cameraFailed) ...[
              IgnorePointer(
                child: CustomPaint(painter: _ScanWindowPainter(window)),
              ),
              Positioned(
                left: AppSpacing.screen,
                right: AppSpacing.screen,
                top: window.bottom + AppSpacing.xl,
                child: Column(
                  children: [
                    Text(
                      'Point your camera at someone\'s Patra code.',
                      textAlign: TextAlign.center,
                      style:
                          context.text.bodyLarge?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Semantics(
                      liveRegion: true,
                      child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppDurations.normal,
                        child: _hint == null
                            ? const SizedBox(height: 40)
                            : GlassPill(
                                key: ValueKey(_hint),
                                child: Text(
                                  _hint!,
                                  textAlign: TextAlign.center,
                                  style: context.text.bodyMedium
                                      ?.copyWith(color: Colors.white),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (controller != null && state != null && !cameraFailed)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (state.torchState != TorchState.unavailable)
                          Builder(builder: (context) {
                            final on = state.torchState == TorchState.on;
                            return GlassCircleButton(
                              tooltip: on ? 'Turn off light' : 'Turn on light',
                              active: on,
                              size: 56,
                              onTap: controller.toggleTorch,
                              child: Icon(
                                on
                                    ? Icons.flashlight_on_rounded
                                    : Icons.flashlight_off_rounded,
                                color: Colors.white,
                              ),
                            );
                          }),
                        // Reading a QR code from a photo isn't supported
                        // on web.
                        if (!kIsWeb) ...[
                          const SizedBox(width: AppSpacing.xl),
                          GlassCircleButton(
                            tooltip: 'Scan a code from your photos',
                            size: 56,
                            onTap: _pickingPhoto ? null : _scanPhoto,
                            child: const Icon(
                              Icons.photo_library_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Darkens everything except the square the code should go in, and draws
/// its corners.
class _ScanWindowPainter extends CustomPainter {
  final Rect window;

  const _ScanWindowPainter(this.window);

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(window, const Radius.circular(24));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(hole),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    final corner = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    const r = 24.0;
    final l = window.left, t = window.top, rt = window.right, b = window.bottom;
    for (final path in [
      Path()
        ..moveTo(l, t + len)
        ..lineTo(l, t + r)
        ..arcToPoint(Offset(l + r, t), radius: const Radius.circular(r))
        ..lineTo(l + len, t),
      Path()
        ..moveTo(rt - len, t)
        ..lineTo(rt - r, t)
        ..arcToPoint(Offset(rt, t + r), radius: const Radius.circular(r))
        ..lineTo(rt, t + len),
      Path()
        ..moveTo(rt, b - len)
        ..lineTo(rt, b - r)
        ..arcToPoint(Offset(rt - r, b), radius: const Radius.circular(r))
        ..lineTo(rt - len, b),
      Path()
        ..moveTo(l + len, b)
        ..lineTo(l + r, b)
        ..arcToPoint(Offset(l, b - r), radius: const Radius.circular(r))
        ..lineTo(l, b - len),
    ]) {
      canvas.drawPath(path, corner);
    }
  }

  @override
  bool shouldRepaint(_ScanWindowPainter old) => old.window != window;
}

/// Shown instead of the camera when it can't start.
class _ScannerError extends StatelessWidget {
  final MobileScannerException error;

  const _ScannerError({required this.error});

  @override
  Widget build(BuildContext context) {
    final (title, message) = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => (
          'Camera access is off',
          'Allow Patra to use your camera in your phone\'s settings to scan '
              'codes.',
        ),
      MobileScannerErrorCode.unsupported => (
          'No camera found',
          'This device doesn\'t have a camera Patra can use.',
        ),
      _ => (
          'Camera didn\'t start',
          'Close this screen and try again.',
        ),
    };
    return ColoredBox(
      color: storyCanvas,
      child: Center(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Semantics(
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined,
                    color: Colors.white, size: 48),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: context.text.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style:
                      context.text.bodyMedium?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
