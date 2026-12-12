import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../theme/theme.dart';
import '../../../widgets/photo_picker.dart';
import '../../../widgets/profile_photo_grid.dart';
import 'signup_widgets.dart';

/// Sign-up photos: the same grid as the profile editor. Optional.
class PhotosStepPage extends StatefulWidget {
  final ValueChanged<List<XFile>> onNext;
  final VoidCallback onBack;

  /// Picks one photo. Defaults to [pickProfilePhoto]; tests pass their own.
  final Future<XFile?> Function(BuildContext context)? pickPhoto;

  const PhotosStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
    this.pickPhoto,
  });

  @override
  State<PhotosStepPage> createState() => _PhotosStepPageState();
}

class _PhotosStepPageState extends State<PhotosStepPage> {
  List<XFile> _photos = [];

  Future<XFile?> _pick() => (widget.pickPhoto ?? pickProfilePhoto)(context);

  Future<void> _add() async {
    if (_photos.length >= ProfilePhotoGrid.maxPhotos) return;
    final picked = await _pick();
    if (picked == null || !mounted) return;
    setState(() => _photos = [..._photos, picked]);
  }

  Future<void> _showOptions(int index) async {
    final action = await showPhotoActions(context, isMain: index == 0);
    if (!mounted) return;
    switch (action) {
      case PhotoAction.makeMain:
        _move(index, 0);
      case PhotoAction.replace:
        final picked = await _pick();
        if (picked == null || !mounted || index >= _photos.length) return;
        setState(() => _photos = [..._photos]..[index] = picked);
      case PhotoAction.remove:
        _remove(index);
      case null:
        break;
    }
  }

  void _move(int from, int to) {
    if (from == to) return;
    setState(() {
      final photos = [..._photos];
      photos.insert(to, photos.removeAt(from));
      _photos = photos;
    });
  }

  void _remove(int index) =>
      setState(() => _photos = [..._photos]..removeAt(index));

  @override
  Widget build(BuildContext context) {
    final count = _photos.length;
    return SignupStepBody(
      actions: SignupActions(
        secondary: SignupSecondaryButton(
          label: 'Skip',
          onPressed: () => widget.onNext(const []),
        ),
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: count == 0 ? null : () => widget.onNext(List.of(_photos)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: AppSpacing.sm),
          SignupHeading(
            title: 'Add your photos',
            subtitle: count == 0
                ? 'Add up to ${ProfilePhotoGrid.maxPhotos}. Profiles with '
                    'photos get far more matches.'
                : '$count/${ProfilePhotoGrid.maxPhotos} added. The first '
                    'is your main photo; hold and drag to reorder.',
            emphasizeSubtitle: count > 0,
          ),
          const SizedBox(height: AppSpacing.xl),
          ProfilePhotoGrid(
            photos: _photos,
            onAdd: _add,
            onTapPhoto: _showOptions,
            onRemove: _remove,
            onMove: _move,
          ),
          const SizedBox(height: AppSpacing.lg),
          const SignupNote(
            icon: Icons.lightbulb_outline_rounded,
            text: 'Clear photos of your face work best. Group shots make it '
                'hard to tell which one is you.',
          ),
        ],
      ),
    );
  }
}
