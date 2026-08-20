import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../models/story_map.dart';

/// Campus search location representation with synonyms for extreme flexibility
class CampusPlace {
  final String name;
  final String description;
  final LatLng coordinates;
  final List<String> synonyms;

  const CampusPlace({
    required this.name,
    required this.description,
    required this.coordinates,
    required this.synonyms,
  });
}

/// A Snapchat-style world map widget with dark theme, Bitmoji-style markers,
/// heat zones, and story hotspots. Centered on TIET Patiala.
class SnapchatWorldMap extends StatefulWidget {
  final List<HeatPoint> heatPoints;
  final Function(HeatPoint) onHeatPointTapped;

  const SnapchatWorldMap({
    Key? key,
    required this.heatPoints,
    required this.onHeatPointTapped,
  }) : super(key: key);

  @override
  State<SnapchatWorldMap> createState() => _SnapchatWorldMapState();
}

class _SnapchatWorldMapState extends State<SnapchatWorldMap>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();

  // Thapar Institute coordinates
  static const LatLng _thaparCenter = LatLng(30.3540, 76.3636);
  static const double _defaultZoom = 16.0;

  // Map style
  int _currentStyleIndex = 0;
  final List<_MapStyle> _mapStyles = [
    _MapStyle(
      name: 'Voyager (Bright)',
      url: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
      subdomains: ['a', 'b', 'c', 'd'],
    ),
    _MapStyle(
      name: 'Minimal (Bright)',
      url: 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
      subdomains: ['a', 'b', 'c', 'd'],
    ),
    _MapStyle(
      name: 'Street',
      url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      subdomains: [],
    ),
    _MapStyle(
      name: 'Satellite',
      url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      subdomains: [],
    ),
  ];

  // Campus search places with exact requested synonyms
  static const List<CampusPlace> _campusPlaces = [
    CampusPlace(
      name: 'COS Complex',
      description: 'The complex besides the playground',
      coordinates: LatLng(30.3528, 76.3615),
      synonyms: ['cos', 'complex besides the playground', 'playground complex'],
    ),
    CampusPlace(
      name: 'Jaggi Cafe',
      description: 'The vibrant campus hangout spot near the academic block',
      coordinates: LatLng(30.3548, 76.3645),
      synonyms: ['jaggi', 'jaggi cafe', 'near academic block', 'academic block hangout'],
    ),
    CampusPlace(
      name: 'CSED Department',
      description: 'Computer Science & Engineering Department',
      coordinates: LatLng(30.3532, 76.3630),
      synonyms: ['csed', 'computer science & engineering', 'cse department', 'engineering block'],
    ),
    CampusPlace(
      name: 'Skywalk',
      description: 'The scenic elevated connector walkway crossing over campus roads',
      coordinates: LatLng(30.3540, 76.3622),
      synonyms: ['skywalk', 'sky walkway', 'elevated walkway', 'skywal', 'sky wal'],
    ),
    CampusPlace(
      name: 'Nirvana Park',
      description: 'A serene green park for quiet relaxation and fresh vibes',
      coordinates: LatLng(30.3522, 76.3605),
      synonyms: ['nirvana', 'nirvana park', 'green park zone', 'peaceful park'],
    ),
    CampusPlace(
      name: 'Kravings',
      description: 'A popular quick food cafeteria & canteen point on campus',
      coordinates: LatLng(30.3552, 76.3655),
      synonyms: ['kravings', 'kraving', 'food point cafe'],
    ),
    CampusPlace(
      name: 'Nescafe',
      description: 'Busy campus coffee kiosk and quick snacks stand',
      coordinates: LatLng(30.3538, 76.3640),
      synonyms: ['nescafe', 'coffee booth', 'quick snacks stand'],
    ),
    CampusPlace(
      name: 'G Block',
      description: 'The academic Block G learning and research zone',
      coordinates: LatLng(30.3556, 76.3620),
      synonyms: ['g block', 'gblock', 'hostel g area', 'block g'],
    ),
  ];

  // Animation
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _myLocationPulse;
  late Animation<double> _myLocationAnimation;

  // Search and UI state
  bool _showFriendsList = false;
  final TextEditingController _searchController = TextEditingController();
  List<CampusPlace> _searchResults = [];
  CampusPlace? _selectedPlace;
  bool _isSearchFocused = false;

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }

    final lowercaseQuery = query.toLowerCase().trim();
    final results = _campusPlaces.where((place) {
      final nameMatches = place.name.toLowerCase().contains(lowercaseQuery);
      final descMatches = place.description.toLowerCase().contains(lowercaseQuery);
      final synonymMatches = place.synonyms.any((synonym) => synonym.toLowerCase().contains(lowercaseQuery));
      return nameMatches || descMatches || synonymMatches;
    }).toList();

    setState(() {
      _searchResults = results;
    });
  }

  void _selectPlace(CampusPlace place) {
    HapticFeedback.mediumImpact();
    _mapController.move(place.coordinates, 17.5);
    setState(() {
      _selectedPlace = place;
      _searchController.text = place.name;
      _isSearchFocused = false;
      _showFriendsList = false;
    });
  }

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);

    _myLocationPulse = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _myLocationAnimation = Tween<double>(begin: 1.0, end: 2.5).animate(
      CurvedAnimation(parent: _myLocationPulse, curve: Curves.easeOut),
    );
    _myLocationPulse.repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _myLocationPulse.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // The actual map
        _buildMap(),

        // Snapchat-style search bar at top
        _buildSearchBar(),

        // Right side controls
        _buildMapControls(),

        // Bottom info panel
        _buildBottomPanel(),

        // Friends list overlay
        if (_showFriendsList) _buildFriendsOverlay(),
      ],
    );
  }

  Widget _buildMap() {
    final style = _mapStyles[_currentStyleIndex];

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _thaparCenter,
        initialZoom: _defaultZoom,
        maxZoom: 18.0,
        minZoom: 3.0,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all,
        ),
        onTap: (tapPosition, point) {
          setState(() {
            _isSearchFocused = false;
          });
        },
      ),
      children: [
        // Tile layer
        TileLayer(
          urlTemplate: style.url,
          subdomains: style.subdomains,
          userAgentPackageName: 'com.example.patra_initial',
          maxZoom: 18,
          tileProvider: CancellableNetworkTileProvider(),
          retinaMode: RetinaMode.isHighDensity(context),
        ),

        // Heat circles (glow zones)
        CircleLayer(
          circles: _buildHeatCircles(),
        ),

        // Selected campus place marker
        if (_selectedPlace != null)
          MarkerLayer(
            markers: [_buildSelectedPlaceMarker()],
          ),

        // Story heat point markers
        MarkerLayer(
          markers: _buildStoryMarkers(),
        ),

        // My location marker (Thapar center as "you")
        MarkerLayer(
          markers: [_buildMyLocationMarker()],
        ),
      ],
    );
  }

  Marker _buildSelectedPlaceMarker() {
    return Marker(
      width: 70,
      height: 70,
      point: _selectedPlace!.coordinates,
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, _) {
          return Transform.scale(
            scale: _pulseAnimation.value,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB5735A), // Patra Terracotta
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFB5735A).withOpacity(0.5),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.stars,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                CustomPaint(
                  size: const Size(12, 6),
                  painter: _TrianglePainter(color: Colors.white),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Darken tiles for Snapchat dark theme
  Widget _darkTileBuilder(BuildContext context, Widget tileWidget, TileImage tile) {
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        0.3, 0, 0, 0, 0,
        0, 0.3, 0, 0, 0,
        0, 0, 0.4, 0, 0,
        0, 0, 0, 1, 0,
      ]),
      child: tileWidget,
    );
  }

  List<CircleMarker> _buildHeatCircles() {
    final circles = <CircleMarker>[];

    for (final hp in widget.heatPoints) {
      final pos = LatLng(hp.location.latitude, hp.location.longitude);

      // Outer glow
      circles.add(CircleMarker(
        point: pos,
        radius: hp.heatRadius * 1.5,
        color: hp.heatColor.withOpacity(0.15),
        borderColor: Colors.transparent,
        borderStrokeWidth: 0,
      ));

      // Inner glow
      circles.add(CircleMarker(
        point: pos,
        radius: hp.heatRadius,
        color: hp.heatColor.withOpacity(0.3),
        borderColor: hp.heatColor.withOpacity(0.5),
        borderStrokeWidth: 1.5,
      ));
    }

    return circles;
  }



  Widget _buildFallbackAvatar(HeatPoint hp) {
    final name = hp.stories.isNotEmpty ? hp.stories.first.username : '?';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      color: const Color(0xFFB5735A), // Hinge terracotta fallback
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  List<Marker> _buildStoryMarkers() {
    return widget.heatPoints.map((hp) {
      final pos = LatLng(hp.location.latitude, hp.location.longitude);

      return Marker(
        width: 60,
        height: 70,
        point: pos,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.mediumImpact();
            widget.onHeatPointTapped(hp);
          },
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, _) {
              final firstStory = hp.stories.isNotEmpty ? hp.stories.first : null;
              final hasUserPhoto = firstStory != null && firstStory.userPhoto.isNotEmpty;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Bitmoji-style avatar bubble showing user profile photo
                  Transform.scale(
                    scale: _pulseAnimation.value,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: hp.heatColor.withOpacity(0.5),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: hasUserPhoto
                                ? Image.network(
                                    firstStory.userPhoto,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) =>
                                        _buildFallbackAvatar(hp),
                                  )
                                : _buildFallbackAvatar(hp),
                          ),
                        ),
                        // Story count badge on the corner if there are multiple stories
                        if (hp.storyCount > 1)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Color(0xFFD4736E), // Hinge rose
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Center(
                                child: Text(
                                  '${hp.storyCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Small triangle pointer
                  CustomPaint(
                    size: const Size(12, 6),
                    painter: _TrianglePainter(color: Colors.white),
                  ),
                ],
              );
            },
          ),
        ),
      );
    }).toList();
  }

  Marker _buildMyLocationMarker() {
    return Marker(
      width: 60,
      height: 60,
      point: _thaparCenter,
      child: AnimatedBuilder(
        animation: _myLocationAnimation,
        builder: (context, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              // Pulse ring
              Container(
                width: 50 * _myLocationAnimation.value,
                height: 50 * _myLocationAnimation.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF4FC3F7).withOpacity(
                    0.3 * (1 - (_myLocationAnimation.value - 1) / 1.5),
                  ),
                ),
              ),
              // Blue dot
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2196F3),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2196F3).withOpacity(0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSearchBar() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 72,
      left: 16,
      right: 16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const SizedBox(width: 16),
                const Icon(Icons.search, color: Color(0xFFB5735A), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    onChanged: _onSearchChanged,
                    onTap: () {
                      setState(() {
                        _isSearchFocused = true;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search Thapar Campus...',
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      _onSearchChanged('');
                      setState(() {
                        _isSearchFocused = false;
                        _selectedPlace = null;
                      });
                    },
                    child: const Icon(Icons.clear, color: Colors.white54, size: 20),
                  ),
                const SizedBox(width: 8),
                // Friends button
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _showFriendsList = !_showFriendsList;
                      if (_showFriendsList) {
                        _isSearchFocused = false;
                      }
                    });
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _showFriendsList
                          ? const Color(0xFFFFEB3B)
                          : Colors.white12,
                    ),
                    child: Icon(
                      Icons.people,
                      color: _showFriendsList ? Colors.black : Colors.white70,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
          
          // Suggestions Dropdown
          if (_isSearchFocused && _searchResults.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 250),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final place = _searchResults[index];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB5735A).withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.location_on,
                        color: Color(0xFFB5735A),
                        size: 18,
                      ),
                    ),
                    title: Text(
                      place.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      place.description,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 12,
                      ),
                    ),
                    onTap: () {
                      _selectPlace(place);
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMapControls() {
    return Positioned(
      right: 16,
      top: MediaQuery.of(context).padding.top + 132, // Shifted down to not overlap with new search bar position
      child: Column(
        children: [
          // Map style toggle
          _buildControlBtn(
            icon: Icons.layers,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() {
                _currentStyleIndex =
                    (_currentStyleIndex + 1) % _mapStyles.length;
              });
            },
            label: _mapStyles[_currentStyleIndex].name,
          ),
          const SizedBox(height: 10),

          // Recenter
          _buildControlBtn(
            icon: Icons.my_location,
            onTap: () {
              HapticFeedback.lightImpact();
              _mapController.move(_thaparCenter, _defaultZoom);
            },
            highlight: true,
          ),
          const SizedBox(height: 10),

          // Zoom in
          _buildControlBtn(
            icon: Icons.add,
            onTap: () {
              final zoom = _mapController.camera.zoom + 1;
              _mapController.move(_mapController.camera.center, zoom.clamp(3.0, 18.0));
            },
          ),
          const SizedBox(height: 6),

          // Zoom out
          _buildControlBtn(
            icon: Icons.remove,
            onTap: () {
              final zoom = _mapController.camera.zoom - 1;
              _mapController.move(_mapController.camera.center, zoom.clamp(3.0, 18.0));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildControlBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool highlight = false,
    String? label,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: highlight
              ? const Color(0xFFFFEB3B)
              : Colors.black.withOpacity(0.65),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white24, width: 0.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: highlight ? Colors.black : Colors.white,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    if (_selectedPlace != null) {
      return Positioned(
        bottom: 0,
        left: 0,
        right: 0,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withOpacity(0.5),
                Colors.black.withOpacity(0.85),
              ],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 30, 16, 115),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFB5735A).withOpacity(0.4), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFB5735A).withOpacity(0.15),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB5735A).withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.stars,
                            color: Color(0xFFB5735A),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedPlace!.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _selectedPlace!.description,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 13,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedPlace = null;
                              _searchController.clear();
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white70,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              _mapController.move(_selectedPlace!.coordinates, 17.5);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB5735A),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.gps_fixed, color: Colors.black, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'Recenter on Spot',
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final totalStories =
        widget.heatPoints.fold<int>(0, (sum, hp) => sum + hp.storyCount);

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withOpacity(0.5),
              Colors.black.withOpacity(0.85),
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 30, 16, 115), // Increased bottom padding to 115 to clear floating navbar
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Location badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on, color: Color(0xFFFFEB3B), size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Thapar Institute of Engineering & Technology',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Action row
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _mapController.move(_thaparCenter, _defaultZoom);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEB3B),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.school, color: Colors.black, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                '$totalStories Stories • Patiala, Punjab',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Live badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFriendsOverlay() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 126, // Shifted down to stay below the adjusted search bar position
      left: 16,
      right: 16,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 300),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.85),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white12),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Friends on Map',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...widget.heatPoints.take(5).map((hp) => _buildFriendRow(hp)),
            if (widget.heatPoints.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No stories nearby yet.\nBe the first to share!',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendRow(HeatPoint hp) {
    final story = hp.stories.isNotEmpty ? hp.stories.first : null;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _mapController.move(
          LatLng(hp.location.latitude, hp.location.longitude),
          17.0,
        );
        setState(() => _showFriendsList = false);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hp.heatColor,
                border: Border.all(color: Colors.white54, width: 1.5),
              ),
              child: Center(
                child: Text(
                  story?.username.substring(0, 1).toUpperCase() ?? '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story?.username ?? 'Unknown',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    hp.location.locationName,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEB3B).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${hp.storyCount}',
                style: const TextStyle(
                  color: Color(0xFFFFEB3B),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapStyle {
  final String name;
  final String url;
  final List<String> subdomains;

  const _MapStyle({
    required this.name,
    required this.url,
    required this.subdomains,
  });
}



class _TrianglePainter extends CustomPainter {
  final Color color;

  _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
