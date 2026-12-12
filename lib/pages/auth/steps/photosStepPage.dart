import 'package:flutter/material.dart';
import 'signup_widgets.dart';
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
  // Must be growable: reordering uses removeAt/insert.
  List<XFile?> imageFiles = List<XFile?>.filled(6, null, growable: true);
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
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (image != null && mounted) {
      setState(() {
        imageFiles[index] = image;
      });
    }
  }

  void _removeImage(int index) {
    setState(() {
      imageFiles[index] = null;
    });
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
    final photoCount = imageFiles.where((file) => file != null).length;
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SignupStepBody(
        actions: SignupActions(
          secondary: SignupSecondaryButton(
            label: 'Skip',
            onPressed: () => widget.onNext([]),
          ),
          primary: SignupPrimaryButton(
            label: 'Continue',
            onPressed: photoCount > 0 ? _proceedToNext : null,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SignupBackButton(onPressed: widget.onBack),
            const SizedBox(height: 16),
            SignupHeading(
              title: 'Add your photos',
              subtitle: photoCount == 0
                  ? 'Add up to 6. Profiles with photos get far more matches. Hold and drag to reorder; the first one is your main photo.'
                  : '$photoCount/6 added. Hold and drag to reorder; the first one is your main photo.',
            ),
            const SizedBox(height: 24),

            // Photo grid using ReorderableWrap
            ReorderableWrap(
              spacing: 8,
              runSpacing: 8,
              maxMainAxisCount: 3,
              needsLongPressDraggable: true,
              children: List.generate(6, (index) {
                final file = imageFiles[index];
                // Fit three tiles per row on narrow (360dp) screens.
                final tileSize = ((MediaQuery.of(context).size.width - 66) / 3)
                    .clamp(80.0, 100.0);
                return GestureDetector(
                  // Key by content so keys follow photos when reordered.
                  key: ValueKey(file?.path ?? 'empty_slot_$index'),
                  onTap: () => pickImage(index),
                  child: Stack(
                    children: [
                      Container(
                        width: tileSize,
                        height: tileSize,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.pinkAccent),
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.pinkAccent.withOpacity(0.1),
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
                                            return Image.memory(snapshot.data!,
                                                fit: BoxFit.cover);
                                          } else {
                                            return Center(
                                                child:
                                                    CircularProgressIndicator());
                                          }
                                        },
                                      )
                                    : Image.file(File(imageFiles[index]!.path),
                                        fit: BoxFit.cover),
                              )
                            : Center(
                                child: Icon(Icons.add_a_photo,
                                    color: Colors.pinkAccent, size: 32),
                              ),
                      ),
                      if (file != null)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Semantics(
                            button: true,
                            label: 'Remove photo',
                            child: GestureDetector(
                              onTap: () => _removeImage(index),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close,
                                    size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                    ],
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
          ],
        ),
      ),
    );
  }
}
