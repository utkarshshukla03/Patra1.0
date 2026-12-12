import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/boost_service.dart';

const _gold = Color(0xFFFFB300);
const _goldDeep = Color(0xFFFF8F00);

/// Profile-tab card to start a boost, watch it count down, and see when the
/// next one is available.
class BoostCard extends StatefulWidget {
  const BoostCard({super.key});

  @override
  State<BoostCard> createState() => _BoostCardState();
}

class _BoostCardState extends State<BoostCard> {
  late final Stream<BoostStatus> _status = BoostService.watchMine();
  Timer? _ticker;
  bool _starting = false;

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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.bolt_rounded, color: _gold),
            SizedBox(width: 8),
            Text('Boost your profile?'),
          ],
        ),
        content: const Text(
          'For the next ${BoostService.durationLabel} you\'ll be the first '
          'profile people see on Home and in Discover.\n\n'
          'You get ${BoostService.cooldownLabel}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: _goldDeep),
            child: const Text('Boost now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    HapticFeedback.mediumImpact();
    setState(() => _starting = true);
    final result = await BoostService.activate();
    if (!mounted) return;
    setState(() => _starting = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: result.isSuccess ? _goldDeep : Colors.red,
        content: Text(result.isSuccess
            ? 'You\'re boosted! You\'ll be shown first for ${BoostService.durationLabel}.'
            : result.error!),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BoostStatus>(
      stream: _status,
      builder: (context, snapshot) {
        final status = snapshot.data;
        if (status == null) return const SizedBox.shrink();

        final now = DateTime.now();
        if (status.isActive(now)) return _active(status, now);
        if (status.canBoost(now)) return _available();
        return _coolingDown(status, now);
      },
    );
  }

  Widget _active(BoostStatus status, DateTime now) {
    final left = status.activeUntil!.difference(now);
    final total = status.startedAt == null
        ? const Duration(minutes: 30)
        : status.activeUntil!.difference(status.startedAt!);
    final progress = total.inSeconds <= 0
        ? 0.0
        : (left.inSeconds / total.inSeconds).clamp(0.0, 1.0);

    return _shell(
      gradient: const LinearGradient(
        colors: [_gold, _goldDeep],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: Colors.white, size: 28),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'You\'re boosted',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _clock(left),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'You\'re the first profile people see on Home and in Discover.',
            style: TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _available() {
    return _shell(
      color: const Color(0xFFFFF8E1),
      border: Border.all(color: _gold.withValues(alpha: 0.5)),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [_gold, _goldDeep]),
            ),
            child: const Icon(Icons.bolt_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Boost your profile',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 2),
                Text(
                  'Be seen first for ${BoostService.durationLabel} · '
                  '${BoostService.cooldownLabel}.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _starting ? null : _startBoost,
            style: FilledButton.styleFrom(
              backgroundColor: _goldDeep,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: _starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Boost'),
          ),
        ],
      ),
    );
  }

  Widget _coolingDown(BoostStatus status, DateTime now) {
    final wait = status.nextAvailableAt!.difference(now);
    return _shell(
      color: Colors.white,
      border: Border.all(color: Colors.grey.shade300),
      child: Row(
        children: [
          Icon(Icons.bolt_rounded, color: Colors.grey.shade400, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Boost used',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your next free boost is ready in ${_humanize(wait)}.',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shell({
    required Widget child,
    Color? color,
    Gradient? gradient,
    BoxBorder? border,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        gradient: gradient,
        border: border,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
              color: Colors.black12, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }

  /// 24:07 style countdown.
  static String _clock(Duration d) {
    final s = d.inSeconds.clamp(0, 359999);
    final minutes = (s ~/ 60).toString().padLeft(2, '0');
    final seconds = (s % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// "14h 20m", "35m", "under a minute".
  static String _humanize(Duration d) {
    if (d.inMinutes < 1) return 'under a minute';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }
}
