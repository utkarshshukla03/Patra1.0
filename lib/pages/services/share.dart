import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/qr_share_service.dart';
import '../../theme/theme.dart';
import '../../widgets/ui/ui.dart';
import '../../widgets/user_avatar.dart';

/// Opens a scanner and returns what it read, or null if the user backed out.
typedef QrScan = Future<String?> Function(BuildContext context);

/// Sends a like to the person whose Patra code was scanned, and tells the
/// user how it went. Returns true if the like was sent.
///
/// Call this from a scanner once one is added (no scanner package works on
/// web yet). [currentUserId] and [sendLike] default to Firebase Auth and
/// [QRShareService].
Future<bool> sendLikeFromQrCode(
  BuildContext context,
  String data, {
  String? currentUserId,
  Future<bool> Function(String userId)? sendLike,
}) async {
  if (!data.startsWith(QRShareService.qrPrefix)) {
    AppSnackbar.error(context, 'That isn\'t a Patra code.');
    return false;
  }
  final targetId = data.substring(QRShareService.qrPrefix.length).trim();
  final me = currentUserId ?? FirebaseAuth.instance.currentUser?.uid;
  if (me == null) {
    AppSnackbar.error(context, 'Log in to send a like.');
    return false;
  }
  if (targetId.isEmpty) {
    AppSnackbar.error(context, 'That isn\'t a Patra code.');
    return false;
  }
  if (targetId == me) {
    AppSnackbar.show(context, 'That\'s your own code.');
    return false;
  }

  final ok = await (sendLike ?? QRShareService.sendLikeRequest)(targetId);
  if (!context.mounted) return ok;
  if (ok) {
    HapticFeedback.lightImpact();
    AppSnackbar.success(
      context,
      'Like sent. If they like you back, it\'s a match.',
    );
  } else {
    AppSnackbar.error(
      context,
      'Couldn\'t send a like. You may have already liked or matched with '
      'them.',
    );
  }
  return ok;
}

/// Shows the signed-in user's Patra code for someone nearby to scan.
///
/// [loadProfile] defaults to the signed-in user's public profile
/// (`uid`, `name`, `photo`, `age`). Pass [onScan] to offer scanning other
/// people's codes; without it the page says scanning isn't available yet.
class ShareProfile extends StatefulWidget {
  final Future<Map<String, dynamic>?> Function()? loadProfile;
  final QrScan? onScan;

  /// Sends a like after a scan. Defaults to [QRShareService].
  final Future<bool> Function(String userId)? sendLike;

  const ShareProfile({
    super.key,
    this.loadProfile,
    this.onScan,
    this.sendLike,
  });

  @override
  State<ShareProfile> createState() => _ShareProfileState();
}

class _ShareProfileState extends State<ShareProfile> {
  Map<String, dynamic>? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static Future<Map<String, dynamic>?> _loadMine() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return QRShareService.getUserInfo(uid);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Map<String, dynamic>? profile;
    try {
      profile = await (widget.loadProfile ?? _loadMine)();
    } catch (_) {
      profile = null;
    }
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _loading = false;
    });
  }

  Future<void> _scan() async {
    final data = await widget.onScan!(context);
    if (data == null || !mounted) return;
    await sendLikeFromQrCode(
      context,
      data,
      currentUserId: _profile?['uid'] as String?,
      sendLike: widget.sendLike,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share profile'),
        actions: [
          if (widget.onScan != null)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              tooltip: 'Scan a code',
              onPressed: _scan,
            ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const AppSkeletonGroup(
        label: 'Loading your code',
        child: _ShareSkeleton(),
      );
    }
    final profile = _profile;
    final uid = profile?['uid'];
    if (profile == null || uid is! String || uid.isEmpty) {
      return AppErrorState(
        message: 'We couldn\'t load your code. Check your connection and '
            'try again.',
        onRetry: _load,
      );
    }

    final name = (profile['name'] as String?)?.trim();
    final age = profile['age'];
    final photo = profile['photo'] is String ? profile['photo'] as String : '';
    final patra = context.patra;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.lg,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Your Patra code',
                    textAlign: TextAlign.center,
                    style: context.text.headlineSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Met someone you\'d like to see again? When they scan this '
                  'code with Patra, they send you a like.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge
                      ?.copyWith(color: patra.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xl),
                _QrCard(
                  data: '${QRShareService.qrPrefix}$uid',
                  photoUrl: photo,
                  name: (name == null || name.isEmpty) ? null : name,
                  age: age is int ? age : null,
                ),
                const SizedBox(height: AppSpacing.xl),
                const _HowItWorks(),
                const SizedBox(height: AppSpacing.lg),
                if (widget.onScan != null)
                  AppButton.secondary(
                    label: 'Scan someone\'s code',
                    icon: Icons.qr_code_scanner_rounded,
                    expand: true,
                    onPressed: _scan,
                  )
                else
                  const _ScanComingNote(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The QR code on a white card (codes need dark-on-light to scan, also in
/// dark mode), with the user's photo in the middle and their name below.
class _QrCard extends StatelessWidget {
  final String data;
  final String photoUrl;
  final String? name;
  final int? age;

  const _QrCard({
    required this.data,
    required this.photoUrl,
    required this.name,
    required this.age,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final title = name == null ? null : (age == null ? name! : '$name, $age');

    final card = Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.floating,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.min(constraints.maxWidth, 260.0);
          final avatarRadius = size * 0.13;
          return Column(
            children: [
              Semantics(
                image: true,
                label: title == null
                    ? 'Your QR code'
                    : 'QR code for $title\'s profile',
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        QrImageView(
                          data: data,
                          size: size,
                          padding: EdgeInsets.zero,
                          backgroundColor: Colors.white,
                          // The photo covers the middle, so use the
                          // highest error correction.
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.ink,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppColors.ink,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: UserAvatar(
                            photoUrl: photoUrl,
                            radius: avatarRadius,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (title != null) ...[
                const SizedBox(height: AppSpacing.lg),
                ExcludeSemantics(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        context.text.titleLarge?.copyWith(color: AppColors.ink),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
      duration: reduceMotion ? Duration.zero : AppDurations.slow,
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
      child: card,
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    (Icons.qr_code_2_rounded, 'Show this code to someone you\'ve met.'),
    (Icons.favorite_rounded, 'When they scan it with Patra, you get a like.'),
    (
      Icons.chat_bubble_rounded,
      'It shows up in Requests. Like them back to match and start chatting.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('How it works', style: context.text.titleMedium),
          ),
          for (final (i, (icon, text)) in _steps.indexed) ...[
            const SizedBox(height: AppSpacing.md),
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        text,
                        semanticsLabel: 'Step ${i + 1}: $text',
                        style: context.text.bodyMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScanComingNote extends StatelessWidget {
  const _ScanComingNote();

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded,
              size: 20, color: patra.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Scanning codes inside Patra is coming in a later update.',
              style:
                  context.text.bodySmall?.copyWith(color: patra.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareSkeleton extends StatelessWidget {
  const _ShareSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              const AppSkeleton.line(width: 180, height: 24),
              const SizedBox(height: AppSpacing.md),
              const AppSkeleton.line(),
              const SizedBox(height: AppSpacing.xs),
              const AppSkeleton.line(width: 220),
              const SizedBox(height: AppSpacing.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 308),
                child: const AspectRatio(
                  aspectRatio: 1,
                  child: AppSkeleton(borderRadius: AppRadius.xlAll),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
