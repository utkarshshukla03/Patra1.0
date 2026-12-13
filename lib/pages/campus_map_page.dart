import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/story.dart';
import '../models/story_map.dart';
import '../services/discover_feed_service.dart';
import '../services/story_service.dart';
import '../theme/theme.dart';
import '../widgets/campus_story_map.dart';
import '../widgets/story_viewer.dart';
import '../widgets/ui/ui.dart';
import 'story_camera_page.dart';

/// Full-screen campus map of stories shared in the last 24 hours.
/// Opened from the map card on the Discover tab.
class CampusMapPage extends StatefulWidget {
  /// Authors whose stories are hidden (blocked either way).
  final Set<String> hiddenUserIds;

  const CampusMapPage({super.key, this.hiddenUserIds = const {}});

  @override
  State<CampusMapPage> createState() => _CampusMapPageState();
}

class _CampusMapPageState extends State<CampusMapPage> {
  final MapController _mapController = MapController();
  StreamSubscription<List<Story>>? _subscription;

  List<Story> _allStories = [];
  final Set<String> _hidden = {};
  List<HeatPoint> _heatPoints = [];
  bool _loading = true;
  bool _failed = false;
  bool _satellite = false;
  bool _locating = false;
  LatLng? _userLocation;

  @override
  void initState() {
    super.initState();
    _hidden.addAll(widget.hiddenUserIds);
    _subscribe();
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = StoryService.getStoriesForMap().listen(
      (stories) {
        if (!mounted) return;
        _allStories = stories;
        setState(() {
          _rebuildPoints();
          _loading = false;
          _failed = false;
        });
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _loading = false;
            _failed = true;
          });
        }
      },
    );
  }

  void _rebuildPoints() {
    _heatPoints = DiscoverFeedService.heatPoints([
      for (final s in _allStories)
        if (!_hidden.contains(s.userId)) s,
    ]);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  int get _storyCount =>
      _heatPoints.fold(0, (sum, point) => sum + point.storyCount);

  void _openStories(HeatPoint point) {
    HapticFeedback.mediumImpact();
    _mapController.move(
      LatLng(point.location.latitude, point.location.longitude),
      _mapController.camera.zoom < 16 ? 16 : _mapController.camera.zoom,
    );
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => StoryViewer(
        // Everyone who posted here, one person after another.
        groups: StoryViewer.groupByAuthor(point.stories),
        // Blocked from the viewer: take their pins off the map.
        onAuthorRemoved: (userId) => setState(() {
          _hidden.add(userId);
          _rebuildPoints();
        }),
      ),
    ));
  }

  void _recenter() {
    HapticFeedback.selectionClick();
    _mapController.move(CampusStoryMap.campusCenter, CampusStoryMap.campusZoom);
  }

  void _toggleSatellite() {
    HapticFeedback.selectionClick();
    setState(() => _satellite = !_satellite);
  }

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    HapticFeedback.selectionClick();
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _toast('Turn on location services to see where you are.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _toast('Location permission is off. Allow it in settings.');
        return;
      }
      final position = await Geolocator.getCurrentPosition()
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final here = LatLng(position.latitude, position.longitude);
      setState(() => _userLocation = here);
      _mapController.move(here, 16.5);
    } catch (_) {
      _toast('Couldn\'t get your location. Try again.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _addStory() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StoryCameraPage()),
    );
  }

  void _toast(String message) {
    if (mounted) AppSnackbar.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final subtitle = _loading
        ? 'Loading stories…'
        : _failed
            ? 'Couldn\'t load stories'
            : _storyCount == 0
                ? 'No stories in the last 24 hours'
                : '$_storyCount ${_storyCount == 1 ? 'story' : 'stories'} '
                    'in the last 24 hours';

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CampusStoryMap(
              controller: _mapController,
              heatPoints: _heatPoints,
              onHeatPointTapped: _openStories,
              satellite: _satellite,
              userLocation: _userLocation,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header: back, title, story count.
                  Row(
                    children: [
                      _RoundButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _MapCard(
                          child: Semantics(
                            header: true,
                            liveRegion: true,
                            label: 'Campus map. $subtitle',
                            excludeSemantics: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Campus map',
                                    style: context.text.titleMedium),
                                Text(
                                  subtitle,
                                  style: context.text.bodySmall?.copyWith(
                                      color: context.patra.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Map controls.
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      children: [
                        _RoundButton(
                          icon: _satellite
                              ? Icons.map_outlined
                              : Icons.satellite_alt,
                          tooltip: _satellite
                              ? 'Show street map'
                              : 'Show satellite map',
                          onTap: _toggleSatellite,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _RoundButton(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Show my location',
                          busy: _locating,
                          onTap: _goToMyLocation,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _RoundButton(
                          icon: Icons.school_rounded,
                          tooltip: 'Back to campus',
                          onTap: _recenter,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // Empty or error hint.
                  if (!_loading && _heatPoints.isEmpty)
                    Center(
                      child: _MapCard(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _failed
                                  ? Icons.wifi_off_rounded
                                  : Icons.location_on_outlined,
                              color: colors.primary,
                              size: 32,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _failed
                                  ? 'Couldn\'t load stories'
                                  : 'Be the first to share a story\n'
                                      'from campus today',
                              textAlign: TextAlign.center,
                              style: context.text.titleSmall,
                            ),
                            if (_failed) ...[
                              const SizedBox(height: AppSpacing.sm),
                              AppButton.text(
                                label: 'Try again',
                                size: AppButtonSize.small,
                                onPressed: () {
                                  setState(() => _loading = true);
                                  _subscribe();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  const Spacer(),
                  Center(
                    child: AppButton(
                      label: 'Share a story here',
                      icon: Icons.add_a_photo_rounded,
                      onPressed: _addStory,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: AppShadows.card,
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: busy ? null : onTap,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppSizes.minTapTarget),
          backgroundColor: colors.surface,
          disabledBackgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
        ),
        icon: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon),
      ),
    );
  }
}

/// White rounded card floating over the map.
class _MapCard extends StatelessWidget {
  final Widget child;

  const _MapCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: context.colors.surface.withValues(alpha: 0.96),
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}
