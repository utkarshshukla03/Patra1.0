import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../utils/text_utils.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/story_map.dart';
import 'user_avatar.dart';

/// The campus map with a glowing circle and an avatar pin for every spot
/// where people shared stories. Used both as the small preview on the
/// Discover tab ([interactive] false) and in the full-screen map.
class CampusStoryMap extends StatelessWidget {
  static const LatLng campusCenter = LatLng(30.3540, 76.3636);
  static const double campusZoom = 15.5;

  static const String _streetTiles =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String _satelliteTiles =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

  final List<HeatPoint> heatPoints;
  final ValueChanged<HeatPoint>? onHeatPointTapped;
  final MapController? controller;
  final bool interactive;
  final bool satellite;
  final LatLng? userLocation;

  const CampusStoryMap({
    super.key,
    required this.heatPoints,
    this.onHeatPointTapped,
    this.controller,
    this.interactive = true,
    this.satellite = false,
    this.userLocation,
  });

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: campusCenter,
        initialZoom: interactive ? campusZoom : campusZoom - 0.5,
        minZoom: 12,
        maxZoom: 18,
        backgroundColor: const Color(0xFFF2EFE9),
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: satellite ? _satelliteTiles : _streetTiles,
          userAgentPackageName: 'com.patra.app',
          maxZoom: 18,
        ),
        CircleLayer(
          circles: [
            for (final point in heatPoints)
              CircleMarker(
                point: _latLng(point),
                radius: point.heatRadius + 10,
                color: AppColors.brandBright.withValues(alpha: 0.18),
                borderColor: AppColors.brandBright.withValues(alpha: 0.35),
                borderStrokeWidth: 1.5,
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (final point in heatPoints)
              Marker(
                point: _latLng(point),
                width: 58,
                height: 58,
                child: _StoryPin(
                  point: point,
                  onTap: onHeatPointTapped == null
                      ? null
                      : () => onHeatPointTapped!(point),
                ),
              ),
            if (userLocation != null)
              Marker(
                point: userLocation!,
                width: 26,
                height: 26,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withValues(alpha: 0.4),
                        blurRadius: 12,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (interactive)
          SimpleAttributionWidget(
            source: Text(satellite ? 'Esri' : 'OpenStreetMap contributors'),
            backgroundColor: Colors.white.withValues(alpha: 0.7),
          ),
      ],
    );
  }

  static LatLng _latLng(HeatPoint point) =>
      LatLng(point.location.latitude, point.location.longitude);
}

/// Avatar of the newest story at a spot, ringed, with a count badge.
class _StoryPin extends StatelessWidget {
  final HeatPoint point;
  final VoidCallback? onTap;

  const _StoryPin({required this.point, this.onTap});

  @override
  Widget build(BuildContext context) {
    final newest = point.stories
        .reduce((a, b) => a.timestamp.isAfter(b.timestamp) ? a : b);
    final names = {
      for (final s in point.stories) TextUtils.formatUsername(s.username)
    }.toList();
    final who = names.length <= 2
        ? names.join(' and ')
        : '${names.take(2).join(', ')} and ${names.length - 2} more';
    final place = newest.location.locationName;
    return Semantics(
      button: onTap != null,
      label: '${point.storyCount} '
          '${point.storyCount == 1 ? 'story' : 'stories'} by $who'
          '${place.isEmpty ? '' : ' at $place'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.brandBright, AppColors.boost],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black26,
                      blurRadius: 8,
                      offset: Offset(0, 3)),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: UserAvatar(photoUrl: newest.userPhoto, radius: 20),
              ),
            ),
            if (point.storyCount > 1)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    '${point.storyCount}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
