import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/theme.dart';
import 'ui/ui.dart';

/// What to do with a photo in [ProfilePhotoGrid], from [showPhotoActions].
enum PhotoAction { makeMain, replace, remove }

/// Asks camera or gallery (gallery only on web, where the camera isn't
/// reliable), then picks one photo sized for upload. Returns null if the
/// user cancels; shows a message if the picker can't open.
Future<XFile?> pickProfilePhoto(BuildContext context) async {
  ImageSource? source = ImageSource.gallery;
  if (!kIsWeb) {
    source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
  }
  if (source == null) return null;
  try {
    return await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
  } catch (e) {
    debugPrint('Image pick failed: $e');
    if (context.mounted) {
      AppSnackbar.error(
        context,
        source == ImageSource.camera
            ? 'Couldn\'t open the camera. Check Patra\'s camera permission.'
            : 'Couldn\'t open your photos. Check Patra\'s photo permission.',
      );
    }
    return null;
  }
}

/// Options for one photo: make it the main one (unless it already is),
/// replace it, or remove it.
Future<PhotoAction?> showPhotoActions(
  BuildContext context, {
  required bool isMain,
}) {
  return showModalBottomSheet<PhotoAction>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final error = context.colors.error;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isMain)
              ListTile(
                leading: const Icon(Icons.star_outline_rounded),
                title: const Text('Make main photo'),
                onTap: () => Navigator.pop(context, PhotoAction.makeMain),
              ),
            ListTile(
              leading: const Icon(Icons.swap_horiz_rounded),
              title: const Text('Replace photo'),
              onTap: () => Navigator.pop(context, PhotoAction.replace),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: error),
              title: Text('Remove photo', style: TextStyle(color: error)),
              onTap: () => Navigator.pop(context, PhotoAction.remove),
            ),
          ],
        ),
      );
    },
  );
}
