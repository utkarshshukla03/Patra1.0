import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/snapchat_world_map.dart';
import '../models/story_map.dart';
import '../services/story_service.dart';
import '../widgets/story_viewer.dart';

class PatraMapPage extends StatefulWidget {
  const PatraMapPage({Key? key}) : super(key: key);

  @override
  State<PatraMapPage> createState() => _PatraMapPageState();
}

class _PatraMapPageState extends State<PatraMapPage> {
  bool _isLoading = true;
  List<HeatPoint> _heatPoints = [];

  @override
  void initState() {
    super.initState();
    _loadMapData();
  }

  void _loadMapData() async {
    try {
      // Listen to real-time stories from StoryService
      StoryService.getStoriesForMap().listen((dbStories) {
        if (mounted) {
          // 1. Load beautiful pre-populated campus mock stories
          final List<UserStory> combinedStories = StoryMapData.getMockStories();

          // 2. Map public Firestore stories to UserStory model objects safely
          final realStories = dbStories.map((story) => UserStory(
                id: story.id,
                userId: story.userId,
                username: story.username,
                userPhoto: story.userPhoto ?? '',
                storyImage: story.storyImage,
                storyText: story.storyText,
                timestamp: story.timestamp,
                location: LocationPoint(
                  latitude: story.location.latitude,
                  longitude: story.location.longitude,
                  locationName: story.location.locationName,
                ),
              )).toList();

          // 3. Merge real-time uploaded public stories with the active campus mock stories
          combinedStories.addAll(realStories);

          // 4. Group & Cluster stories into heat zones based on geographical proximity
          final heatPoints = StoryMapData.generateHeatPoints(combinedStories);

          setState(() {
            _heatPoints = heatPoints;
            _isLoading = false;
          });
        }
      }, onError: (err) {
        print('Error loading stream data: $err');
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      });
    } catch (e) {
      print('Error loading map data: $e');
      if (mounted) {
        setState(() {
          _heatPoints = [];
          _isLoading = false;
        });
      }
    }
  }

  void _onHeatPointTapped(HeatPoint heatPoint) {
    HapticFeedback.mediumImpact();

    // Show story viewer with stories from this heat point
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => StoryViewer(
          stories: heatPoint.stories,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;

          var tween = Tween(begin: begin, end: end).chain(
            CurveTween(curve: curve),
          );

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: Stack(
        children: [
          // Snapchat-style world map
          if (!_isLoading)
            SnapchatWorldMap(
              heatPoints: _heatPoints,
              onHeatPointTapped: _onHeatPointTapped,
            ),

          // Loading state
          if (_isLoading) _buildLoadingState(),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A1A),
            Color(0xFF2D2D2D),
            Color(0xFF1A1A1A),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFB5735A),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Icon(
                Icons.map,
                color: Colors.black,
                size: 30,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Loading Story Map...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Discovering stories around Thapar',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 30),
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB5735A)),
              strokeWidth: 3,
            ),
          ],
        ),
      ),
    );
  }
}
