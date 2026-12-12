import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/boost_service.dart';
import '../theme/theme.dart';
import 'ui/ui.dart';

/// Profile-tab card to start a boost, watch it count down, and see when the
/// next one is available.
///
/// [status], [activate] and [clock] default to [BoostService] and the real
/// time; tests pass their own.
class BoostCard extends StatefulWidget {
  final Stream<BoostStatus>? status;
  final Future<BoostResult> Function()? activate;
  final DateTime Function()? clock;

  const BoostCard({super.key, this.status, this.activate, this.clock});

  /// "24:07": minutes and seconds left on an active boost.
  static String countdown(Duration d) {
    final s = d.inSeconds.clamp(0, 359999);
    final minutes = (s ~/ 60).toString().padLeft(2, '0');
    final seconds = (s % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// "14h 20m", "35m", "under a minute": time until the next boost.
  static String waitLabel(Duration d) {
    if (d.inMinutes < 1) return 'under a minute';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  /// Minutes left, for screen readers: read once a minute rather than
  /// every second.
  static String minutesLeftLabel(Duration d) {
    final minutes = (d.inSeconds / 60).ceil();
    if (minutes <= 1) return 'less than a minute left';
    return '$minutes minutes left';
  }

  @override
  State<BoostCard> createState() => _BoostCardState();
}

class _BoostCardState extends State<BoostCard> {
  late final Stream<BoostStatus> _status =
      widget.status ?? BoostService.watchMine();
  Timer? _ticker;
  bool _starting = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    // Redraw every second so the countdowns stay current.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _startBoost() async {
    if (_starting) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Boost your profile?',
      message: 'For the next ${BoostService.durationLabel} you\'ll be the '
          'first profile people see on Home and in Discover.\n\n'
          'You get ${BoostService.cooldownLabel}.',
      confirmLabel: 'Boost now',
      cancelLabel: 'Not now',
    );
    if (!confirmed || !mounted) return;

    HapticFeedback.mediumImpact();
    setState(() => _starting = true);
    final result = await (widget.activate ?? BoostService.activate)();
    if (!mounted) return;
    setState(() => _starting = false);

    if (result.isSuccess) {
      AppSnackbar.success(
        context,
        'You\'re boosted for ${BoostService.durationLabel}.',
      );
    } else {
      AppSnackbar.error(context, result.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BoostStatus>(
      stream: _status,
      builder: (context, snapshot) {
        // A boost is an extra, not core to the profile: if its status
        // can't load, leave the card out instead of showing an error.
        if (snapshot.hasError) return const SizedBox.shrink();
        final status = snapshot.data;
        if (status == null) {
          return const AppSkeletonGroup(
            label: 'Loading boost',
            child: AppSkeleton(height: 88, borderRadius: AppRadius.lgAll),
          );
        }

        final now = _now();
        if (status.isActive(now)) return _active(status, now);
        if (status.canBoost(now)) return _available();
        return _coolingDown(status, now);
      },
    );
  }

  Widget _active(BoostStatus status, DateTime now) {
    final patra = context.patra;
    final fg = patra.onBoost;
    final left = status.activeUntil!.difference(now);
    final total = status.startedAt == null
        ? BoostService.duration
        : status.activeUntil!.difference(status.startedAt!);
    final progress = total.inSeconds <= 0
        ? 0.0
        : (left.inSeconds / total.inSeconds).clamp(0.0, 1.0);

    return Semantics(
      container: true,
      label: 'You\'re boosted, ${BoostCard.minutesLeftLabel(left)}. '
          'You\'re the first profile people see on Home and in Discover.',
      child: ExcludeSemantics(
        child: _Shell(
          color: patra.boost,
          shadow: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.bolt_rounded, color: fg, size: 28),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'You\'re boosted',
                      style: context.text.titleMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // Scales down instead of squeezing the title out at
                  // large text sizes.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        BoostCard.countdown(left),
                        style: context.text.headlineSmall?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You\'re the first profile people see on Home and in '
                'Discover.',
                style: context.text.bodyMedium?.copyWith(color: fg),
              ),
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: AppRadius.pillAll,
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  color: fg,
                  backgroundColor: fg.withValues(alpha: 0.18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _available() {
    final colors = context.colors;
    final patra = context.patra;
    return _Shell(
      color: colors.surface,
      borderColor: patra.boost.withValues(alpha: 0.6),
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BoltBadge(background: patra.boost, foreground: patra.onBoost),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Boost your profile', style: context.text.titleMedium),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'Be seen first for ${BoostService.durationLabel}. '
                      'You get ${BoostService.cooldownLabel}.',
                      style: context.text.bodyMedium
                          ?.copyWith(color: patra.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // AppButton in the boost colours, so it keeps the standard
          // loading, disabled and touch-target behaviour.
          Theme(
            data: context.theme.copyWith(
              colorScheme: colors.copyWith(
                primary: patra.boost,
                onPrimary: patra.onBoost,
              ),
            ),
            child: AppButton(
              label: 'Boost now',
              icon: Icons.bolt_rounded,
              expand: true,
              isLoading: _starting,
              onPressed: _startBoost,
            ),
          ),
        ],
      ),
    );
  }

  Widget _coolingDown(BoostStatus status, DateTime now) {
    final colors = context.colors;
    final patra = context.patra;
    final wait = status.nextAvailableAt!.difference(now);
    return Semantics(
      container: true,
      child: _Shell(
        color: colors.surfaceContainerLow,
        borderColor: colors.outlineVariant,
        child: Row(
          children: [
            _BoltBadge(
              background: colors.surfaceContainerHighest,
              foreground: patra.textTertiary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Boost used', style: context.text.titleMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Your next free boost is ready in '
                    '${BoostCard.waitLabel(wait)}.',
                    style: context.text.bodyMedium
                        ?.copyWith(color: patra.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  final Widget child;
  final Color color;
  final Color? borderColor;
  final bool shadow;

  const _Shell({
    required this.child,
    required this.color,
    this.borderColor,
    this.shadow = false,
  });

  @override
  Widget build(BuildContext context) {
    final light = context.theme.brightness == Brightness.light;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: color,
        border: borderColor == null ? null : Border.all(color: borderColor!),
        borderRadius: AppRadius.lgAll,
        boxShadow: shadow && light ? AppShadows.card : null,
      ),
      child: child,
    );
  }
}

class _BoltBadge extends StatelessWidget {
  final Color background;
  final Color foreground;

  const _BoltBadge({required this.background, required this.foreground});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(Icons.bolt_rounded, color: foreground),
    );
  }
}
