import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../services/story_service.dart';
import '../services/cloudinary_service.dart';
import '../resources/auth_method.dart';
import '../models/user.dart' as UserModel;
import '../widgets/glassmorphism_loading_dialog.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;

class StoryEditPage extends StatefulWidget {
  final String imagePath;
  final bool isFromCamera;

  const StoryEditPage({
    super.key,
    required this.imagePath,
    required this.isFromCamera,
  });

  @override
  State<StoryEditPage> createState() => _StoryEditPageState();
}

class _StoryEditPageState extends State<StoryEditPage> {
  final TextEditingController _textController = TextEditingController();
  bool _isTextMode = false;
  bool _isLocationEnabled = false;
  Position? _currentPosition;
  String? _locationName;
  List<StorySticker> _stickers = [];
  int _selectedTextColor = 0;
  Offset? _textPosition;

  final List<Color> _textColors = [
    Colors.white,
    Colors.black,
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.yellow,
    Colors.purple,
    Colors.orange,
  ];

  final List<String> _stickerEmojis = [
    '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂', '🙂', '🙃',
    '😉', '😊', '😇', '🥰', '😍', '🤩', '😘', '😗', '😚', '😙',
    '😋', '😛', '😜', '🤪', '😝', '🤑', '🤗', '🤭', '🤫', '🤔',
    '🤐', '🤨', '😐', '😑', '😶', '😏', '😒', '🙄', '😬', '🤥',
    '😔', '😪', '🤤', '😴', '😷', '🤒', '🤕', '🤢', '🤮', '🤧',
    '🥵', '🥶', '🥴', '😵', '🤯', '🤠', '🥳', '🥸', '😎', '🤓',
    '🧐', '😕', '😟', '🙁', '❤️', '🧡', '💛', '💚', '💙', '💜',
    '🖤', '🤍', '🤎', '💔', '❣️', '💕', '💞', '💓', '💗', '💖',
    '💘', '💝', '💟', '☮️', '✝️', '☪️', '🕉️', '☸️', '✡️', '🔯',
    '🕎', '☯️', '☦️', '🛐', '⛎', '♈', '♉', '♊', '♋', '♌',
    '♍', '♎', '♏', '♐', '🔥', '💯', '💢', '💨', '💫', '💦',
    '💤', '🌟'
  ];

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location services are disabled')),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Location permissions are denied')),
            );
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location permissions are permanently denied'),
            ),
          );
        }
        return;
      }

      setState(() {
        _isLocationEnabled = true;
        _locationName = 'Locating...';
      });

      Position position = await Geolocator.getCurrentPosition();

      // Proximity search for exact custom campus landmark spots
      String resolvedName = 'Patra Campus';
      double closestDistance = double.infinity;
      String? closestCampusName;

      final campusPlaces = [
        {'name': 'COS Complex', 'lat': 30.3528, 'lng': 76.3615},
        {'name': 'Jaggi Cafe', 'lat': 30.3548, 'lng': 76.3645},
        {'name': 'CSED Department', 'lat': 30.3532, 'lng': 76.3630},
        {'name': 'Skywalk', 'lat': 30.3540, 'lng': 76.3622},
        {'name': 'Nirvana Park', 'lat': 30.3522, 'lng': 76.3605},
        {'name': 'Kravings', 'lat': 30.3552, 'lng': 76.3655},
        {'name': 'Nescafe', 'lat': 30.3538, 'lng': 76.3640},
        {'name': 'G Block', 'lat': 30.3556, 'lng': 76.3620},
      ];

      for (var place in campusPlaces) {
        double dist = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          place['lat'] as double,
          place['lng'] as double,
        );
        if (dist < closestDistance) {
          closestDistance = dist;
          closestCampusName = place['name'] as String;
        }
      }

      // If user is within 150 meters of a campus landmark spot, lock it!
      if (closestDistance < 150 && closestCampusName != null) {
        resolvedName = closestCampusName;
      } else {
        // Fallback to OpenStreetMap Nominatim reverse geocoding API
        try {
          final url = Uri.parse(
            'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1'
          );
          final response = await http.get(url, headers: {
            'User-Agent': 'PatraApp_StoryEditor'
          });
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            final address = data['address'];
            if (address != null) {
              resolvedName = address['road'] ?? address['suburb'] ?? address['neighbourhood'] ?? address['city'] ?? address['amenity'] ?? data['display_name'] ?? 'Patra Campus';
              if (resolvedName.length > 28) {
                resolvedName = '${resolvedName.substring(0, 28)}...';
              }
            } else if (data['display_name'] != null) {
              resolvedName = data['display_name'];
              if (resolvedName.length > 28) {
                resolvedName = '${resolvedName.substring(0, 28)}...';
              }
            }
          }
        } catch (e) {
          print('Error calling reverse geocoding API: $e');
        }
      }

      setState(() {
        _currentPosition = position;
        _locationName = resolvedName;
      });
    } catch (e) {
      print('Error getting location: $e');
      setState(() {
        _locationName = 'Patra Campus';
      });
    }
  }

  void _addSticker(String emoji) {
    setState(() {
      _stickers.add(StorySticker(
        emoji: emoji,
        position: Offset(
          MediaQuery.of(context).size.width * 0.5,
          MediaQuery.of(context).size.height * 0.4,
        ),
        size: 50,
      ));
    });
  }

  void _removeSticker(int index) {
    setState(() {
      _stickers.removeAt(index);
    });
  }

  Future<void> _retakePhoto() async {
    Navigator.pop(context);
  }

  void _showVisibilitySelectorSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Share Story',
              style: TextStyle(
                fontFamily: 'Ginger',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3436),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose how you want other users to see your story.',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),

            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                _uploadStory(isPublic: true);
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C5CE7).withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF6C5CE7).withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFF6C5CE7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.public,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Post Publicly (Map & Matches)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF2D3436),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Visible on the Patra Map to everyone and to your Matches.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                _uploadStory(isPublic: false);
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFB5735A).withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFB5735A).withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFB5735A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_person_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Post Privately (Matches Only)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF2D3436),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Only shown to your Matches in the chat avatar section.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadStory({required bool isPublic}) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const GlassmorphismLoadingDialog(),
    );

    try {
      final currentUser = auth.FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not authenticated')),
        );
        return;
      }

      String? imageUrl;
      if (kIsWeb) {
        imageUrl = widget.imagePath;
      } else {
        File imageFileForUpload = File(widget.imagePath);
        imageUrl = await CloudinaryService().uploadImage(imageFileForUpload);
      }

      if (imageUrl == null) {
        throw Exception('Failed to process image');
      }

      final currentUserData = await AuthMethods().getUserProfile();
      if (currentUserData == null) {
        throw Exception('Failed to get user profile');
      }

      final userModel = UserModel.User(
        uid: currentUser.uid,
        username: currentUserData['username'] ?? '',
        email: currentUserData['email'] ?? '',
        photoUrl: currentUserData['photoUrls']?.isNotEmpty == true
            ? currentUserData['photoUrls'][0]
            : '',
        bio: currentUserData['bio'],
        photoUrls: List<String>.from(currentUserData['photoUrls'] ?? []),
        interests: List<String>.from(currentUserData['interests'] ?? []),
        orientation: List<String>.from(currentUserData['orientation'] ?? []),
        age: currentUserData['age'],
        gender: currentUserData['gender'],
        location: currentUserData['location'],
      );

      final storyImageFile = XFile(widget.imagePath);

      await StoryService.createStory(
        imageFile: storyImageFile,
        currentUser: userModel,
        caption: _textController.text,
        locationName: _locationName ?? 'Unknown Location',
        latitude: _currentPosition?.latitude,
        longitude: _currentPosition?.longitude,
        isPublic: isPublic,
      );

      Navigator.pop(context); // Close loading dialog
      Navigator.pop(context); // Go back to profile

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story uploaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      print('Error uploading story: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to upload story: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildCircularButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.35),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.15),
                width: 1,
              ),
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  void _showStickersBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.55,
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E).withOpacity(0.95),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            border: Border.all(
              color: Colors.white.withOpacity(0.1),
              width: 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Add Sticker / Emoji',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: _stickerEmojis.length,
                      itemBuilder: (context, index) {
                        return GestureDetector(
                          onTap: () {
                            _addSticker(_stickerEmojis[index]);
                            Navigator.pop(context);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.05),
                                width: 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _stickerEmojis[index],
                                style: const TextStyle(
                                  inherit: false,
                                  fontSize: 32,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _textPosition ??= Offset(
      MediaQuery.of(context).size.width / 2,
      MediaQuery.of(context).size.height * 0.35,
    );
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Image
          Positioned.fill(
            child: kIsWeb
                ? Image.network(
                    widget.imagePath,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey[800],
                        child: const Center(
                          child: Icon(
                            Icons.error,
                            color: Colors.white,
                            size: 48,
                          ),
                        ),
                      );
                    },
                  )
                : Image.file(
                    File(widget.imagePath),
                    fit: BoxFit.cover,
                  ),
          ),

          // Text Overlay (Draggable like Instagram)
          if (_textController.text.isNotEmpty && _textPosition != null)
            Positioned(
              left: _textPosition!.dx - (MediaQuery.of(context).size.width - 48) / 2,
              top: _textPosition!.dy - 40,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _textPosition = Offset(
                      _textPosition!.dx + details.delta.dx,
                      _textPosition!.dy + details.delta.dy,
                    );
                  });
                },
                child: Container(
                  width: MediaQuery.of(context).size.width - 48,
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.15),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          _textController.text,
                          style: TextStyle(
                            color: _textColors[_selectedTextColor],
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Stickers
          ...(_stickers.asMap().entries.map((entry) {
            int index = entry.key;
            StorySticker sticker = entry.value;
            return Positioned(
              left: sticker.position.dx - sticker.size / 2,
              top: sticker.position.dy - sticker.size / 2,
              child: GestureDetector(
                onTap: () => _removeSticker(index),
                onPanUpdate: (details) {
                  setState(() {
                    _stickers[index] = StorySticker(
                      emoji: sticker.emoji,
                      position: Offset(
                        sticker.position.dx + details.delta.dx,
                        sticker.position.dy + details.delta.dy,
                      ),
                      size: sticker.size,
                    );
                  });
                },
                child: Container(
                  width: sticker.size,
                  height: sticker.size,
                  decoration: const BoxDecoration(
                    color: Colors.transparent,
                  ),
                  child: Center(
                    child: Text(
                      sticker.emoji,
                      style: TextStyle(
                        inherit: false,
                        fontSize: sticker.size * 0.9,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList()),

          // Location tag
          if (_isLocationEnabled && _locationName != null)
            Positioned(
              bottom: 140,
              left: 24,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.15),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Color(0xFFB5735A),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _locationName!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                        if (_locationName == 'Locating...') ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Top Controls
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircularButton(
                  icon: Icons.close,
                  onTap: () => Navigator.pop(context),
                ),
                
                Row(
                  children: [
                    _buildCircularButton(
                      icon: Icons.text_fields,
                      onTap: () {
                        setState(() {
                          _isTextMode = !_isTextMode;
                        });
                      },
                    ),
                    const SizedBox(width: 12),
                    
                    _buildCircularButton(
                      icon: Icons.location_on_outlined,
                      iconColor: _isLocationEnabled ? const Color(0xFFB5735A) : Colors.white,
                      onTap: _getCurrentLocation,
                    ),
                    const SizedBox(width: 12),
                    
                    _buildCircularButton(
                      icon: Icons.face_outlined,
                      onTap: _showStickersBottomSheet,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Text Input Mode
          if (_isTextMode)
            Positioned.fill(
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: Container(
                    color: Colors.black.withOpacity(0.75),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'ADD CAPTION',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 24),
                        
                        Container(
                          height: 48,
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          child: Center(
                            child: ListView.builder(
                              shrinkWrap: true,
                              scrollDirection: Axis.horizontal,
                              itemCount: _textColors.length,
                              itemBuilder: (context, index) {
                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedTextColor = index;
                                    });
                                  },
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    margin: const EdgeInsets.symmetric(horizontal: 6),
                                    decoration: BoxDecoration(
                                      color: _textColors[index],
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _selectedTextColor == index
                                            ? Colors.white
                                            : Colors.white24,
                                        width: _selectedTextColor == index ? 3 : 1.5,
                                      ),
                                      boxShadow: [
                                        if (_selectedTextColor == index)
                                          BoxShadow(
                                            color: _textColors[index].withOpacity(0.4),
                                            blurRadius: 8,
                                            spreadRadius: 2,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),

                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.15),
                              width: 1,
                            ),
                          ),
                          child: TextField(
                            controller: _textController,
                            style: TextStyle(
                              color: _textColors[_selectedTextColor],
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Type your message...',
                              hintStyle: TextStyle(color: Colors.white38),
                              border: InputBorder.none,
                            ),
                            maxLines: 4,
                            autofocus: true,
                          ),
                        ),
                        const SizedBox(height: 30),

                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _isTextMode = false;
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 40,
                              vertical: 16,
                            ),
                            elevation: 5,
                          ),
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Bottom Controls
          Positioned(
            bottom: 50,
            left: 24,
            right: 24,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _retakePhoto,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.2),
                              width: 1.5,
                            ),
                          ),
                          child: const Center(
                            child: Text(
                              'Retake',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                
                Expanded(
                  child: GestureDetector(
                    onTap: _showVisibilitySelectorSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF6C5CE7),
                            Color(0xFFB5735A),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6C5CE7).withOpacity(0.4),
                            blurRadius: 15,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          'Share',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StorySticker {
  final String emoji;
  final Offset position;
  final double size;

  StorySticker({
    required this.emoji,
    required this.position,
    required this.size,
  });
}
