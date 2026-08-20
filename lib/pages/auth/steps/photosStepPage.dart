import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:reorderables/reorderables.dart';

class PhotosStepPage extends StatefulWidget {
  final Function(List<XFile>) onNext;
  final VoidCallback onBack;

  const PhotosStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<PhotosStepPage> createState() => _PhotosStepPageState();
}

class _PhotosStepPageState extends State<PhotosStepPage>
    with TickerProviderStateMixin {
  List<XFile?> imageFiles = List.filled(6, null);
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    // Start fade in animation
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> pickImage(int index) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        imageFiles[index] = image;
      });
    }
  }

  void _proceedToNext() {
    // Filter out null images and get the actual files
    List<XFile> actualImages =
        imageFiles.where((file) => file != null).cast<XFile>().toList();

    // Photos are optional - user can proceed without any photos
    widget.onNext(actualImages);
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),

                      // Back button
                      GestureDetector(
                        onTap: widget.onBack,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.arrow_back_ios,
                            color: Colors.grey[600],
                            size: 24,
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // App name/branding
                      Center(
                        child: Column(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: const Color(0xFFB5735A), // Classic Hinge Terracotta
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFB5735A).withOpacity(0.2),
                                    spreadRadius: 1,
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.photo_camera,
                                size: 30,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Patra',
                              style: TextStyle(
                                fontFamily: 'StyleScript',
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Photos heading
                      Text(
                        'Add up to 6 photos of yourself',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Optional subtitle
                      Text(
                        'Photos help others connect with you (optional)',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Photo grid using ReorderableWrap
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: ReorderableWrap(
                              spacing: 8,
                              runSpacing: 8,
                              maxMainAxisCount: 3,
                              needsLongPressDraggable: true,
                              children: List.generate(6, (index) {
                                return GestureDetector(
                                  key: ValueKey(index),
                                  onTap: () => pickImage(index),
                                  child: Container(
                                    width: 90,
                                    height: 90,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: const Color(0xFFE5DFD5)),
                                      borderRadius: BorderRadius.circular(12),
                                      color: const Color(0xFFF3EFE9),
                                    ),
                                    child: imageFiles[index] != null
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: kIsWeb
                                                ? FutureBuilder<Uint8List>(
                                                    future:
                                                        imageFiles[index]!.readAsBytes(),
                                                    builder: (context, snapshot) {
                                                      if (snapshot.hasData) {
                                                        return Image.memory(
                                                            snapshot.data!,
                                                            fit: BoxFit.cover);
                                                      } else {
                                                        return const Center(
                                                            child:
                                                                CircularProgressIndicator(
                                                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB5735A)),
                                                            ));
                                                      }
                                                    },
                                                  )
                                                : Image.file(
                                                    File(imageFiles[index]!.path),
                                                    fit: BoxFit.cover),
                                          )
                                        : const Center(
                                            child: Icon(Icons.add_a_photo,
                                                color: Color(0xFFB5735A), size: 28),
                                          ),
                                  ),
                                );
                              }),
                              onReorder: (oldIndex, newIndex) {
                                setState(() {
                                  final temp = imageFiles.removeAt(oldIndex);
                                  imageFiles.insert(newIndex, temp);
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Buttons row
                      Row(
                        children: [
                          // Skip button
                          Expanded(
                            child: GestureDetector(
                              onTap: () => widget.onNext([]), // Skip with no photos
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.grey[400]!,
                                    width: 2,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Skip for now',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 15),

                          // Continue button
                          Expanded(
                            flex: 2,
                            child: GestureDetector(
                              onTap: _proceedToNext,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB5735A),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Text(
                                    imageFiles.any((file) => file != null)
                                        ? 'Continue'
                                        : 'Continue without photos',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
