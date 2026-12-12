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
import '../widgets/campus_story_map.dart';
import '../widgets/story_viewer.dart';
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

  List<HeatPoint> _heatPoints = [];
  bool _loading = true;
  bool _satellite = false;
  bool _locating = false;
  LatLng? _userLocation;

  @override
  void initState() {
    super.initState();
    _subscription = StoryService.getStoriesForMap().listen(
      (stories) {
        if (!mounted) return;
        setState(() {
          _heatPoints = DiscoverFeedService.heatPoints([
            for (final s in stories)
              if (!widget.hiddenUserIds.contains(s.userId)) s,
          ]);
          _loading = false;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _loading = false);
      },
    );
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
      builder: (_) => StoryViewer(stories: point.stories),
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
      _toast('Could not get your location. Try again.');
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
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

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

          // Header: back, title, story count.
          Positioned(
            top: topInset + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                _RoundButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _GlassPill(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Campus map',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          _loading
                              ? 'Loading stories…'
                              : _storyCount == 0
                                  ? 'No stories in the last 24 hours'
                                  : '$_storyCount ${_storyCount == 1 ? 'story' : 'stories'} in the last 24 hours',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Map controls.
          Positioned(
            right: 16,
            top: topInset + 84,
            child: Column(
              children: [
                _RoundButton(
                  icon: _satellite ? Icons.map_outlined : Icons.satellite_alt,
                  tooltip: _satellite ? 'Street map' : 'Satellite',
                  onTap: _toggleSatellite,
                ),
                const SizedBox(height: 10),
                _RoundButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'My location',
                  busy: _locating,
                  onTap: _goToMyLocation,
                ),
                const SizedBox(height: 10),
                _RoundButton(
                  icon: Icons.school_rounded,
                  tooltip: 'Back to campus',
                  onTap: _recenter,
                ),
              ],
            ),
          ),

          // Empty state hint.
          if (!_loading && _heatPoints.isEmpty)
            Center(
              child: _GlassPill(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: Colors.pink.shade400, size: 32),
                    const SizedBox(height: 6),
                    const Text(
                      'Be the first to share a story\nfrom campus today',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),

          // Add story.
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 24,
            child: Center(
              child: FilledButton.icon(
                onPressed: _addStory,
                icon: const Icon(Icons.add_a_photo_rounded),
                label: const Text('Share a story here'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.pink.shade700,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  textStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  elevation: 4,
                ),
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
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: IconButton(
        tooltip: tooltip,
        onPressed: busy ? null : onTap,
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, color: Colors.black87),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final Widget child;

  const _GlassPill({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
              color: Colors.black12, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: child,
    );
  }
}
