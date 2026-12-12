import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/theme.dart';
import 'ui/ui.dart';

/// The photo editor on the profile page: up to [maxPhotos] portrait tiles,
/// three to a row. The first photo is the main one.
///
/// - Tap an empty tile to add a photo, or a photo for its options.
/// - The ✕ on a photo removes it.
/// - Long-press and drag a photo onto another to move it there. Screen
///   reader users get "Move earlier" / "Move later" actions instead.
///
/// [photos] holds saved photo URLs (String) and newly picked files (XFile).
class ProfilePhotoGrid extends StatelessWidget {
  static const int maxPhotos = 6;
  static const double _gap = AppSpacing.sm;

  final List<Object> photos;
  final VoidCallback onAdd;
  final ValueChanged<int> onTapPhoto;
  final ValueChanged<int> onRemove;
  final void Function(int from, int to) onMove;

  /// Disables every control, e.g. while saving.
  final bool enabled;

  const ProfilePhotoGrid({
    super.key,
    required this.photos,
    required this.onAdd,
    required this.onTapPhoto,
    required this.onRemove,
    required this.onMove,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth - _gap * 2) / 3;
      final size = Size(width, width * 4 / 3);
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (var i = 0; i < maxPhotos; i++)
            SizedBox.fromSize(
              size: size,
              child: i < photos.length
                  ? _buildPhoto(context, i, size)
                  : _EmptyTile(
                      isNext: i == photos.length,
                      onTap: enabled ? onAdd : null,
                    ),
            ),
        ],
      );
    });
  }

  Widget _buildPhoto(BuildContext context, int index, Size size) {
    final tile = _PhotoTile(
      photo: photos[index],
      index: index,
      count: photos.length,
      onTap: enabled ? () => onTapPhoto(index) : null,
      onRemove: enabled ? () => onRemove(index) : null,
      onMove: enabled ? onMove : null,
    );
    if (!enabled || photos.length < 2) return tile;

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => onMove(details.data, index),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return LongPressDraggable<int>(
          data: index,
          feedback: Material(
            color: Colors.transparent,
            elevation: 8,
            borderRadius: AppRadius.mdAll,
            child: SizedBox.fromSize(
              size: size,
              child: ClipRRect(
                borderRadius: AppRadius.mdAll,
                child: photoImage(photos[index]),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: tile),
          child: AnimatedContainer(
            duration: AppDurations.fast,
            decoration: BoxDecoration(
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: hovering ? context.colors.primary : Colors.transparent,
                width: 3,
              ),
            ),
            child: tile,
          ),
        );
      },
    );
  }

  /// A saved URL or a newly picked file, cropped to fill.
  static Widget photoImage(Object photo) {
    if (photo is String) return AppNetworkPhoto(url: photo);
    final file = photo as XFile;
    Widget error(BuildContext context, Object e, StackTrace? st) =>
        const ColoredBox(
          color: Colors.black12,
          child: Center(child: Icon(Icons.broken_image_outlined)),
        );
    // XFile.path is a blob URL on web and a file path on mobile.
    return kIsWeb
        ? Image.network(file.path, fit: BoxFit.cover, errorBuilder: error)
        : Image.file(File(file.path), fit: BoxFit.cover, errorBuilder: error);
  }
}

class _PhotoTile extends StatelessWidget {
  final Object photo;
  final int index;
  final int count;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final void Function(int from, int to)? onMove;

  const _PhotoTile({
    required this.photo,
    required this.index,
    required this.count,
    required this.onTap,
    required this.onRemove,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final isMain = index == 0;
    final move = onMove;
    return Semantics(
      button: true,
      label: 'Photo ${index + 1} of $count${isMain ? ', main photo' : ''}',
      hint: 'Opens photo options',
      customSemanticsActions: {
        if (move != null && index > 0)
          const CustomSemanticsAction(label: 'Move earlier'): () =>
              move(index, index - 1),
        if (move != null && index < count - 1)
          const CustomSemanticsAction(label: 'Move later'): () =>
              move(index, index + 1),
      },
      child: ClipRRect(
        borderRadius: AppRadius.mdAll,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(child: ProfilePhotoGrid.photoImage(photo)),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap),
            ),
            if (isMain)
              const Positioned(
                left: AppSpacing.xs,
                bottom: AppSpacing.xs,
                child: ExcludeSemantics(
                  child: AppTag(label: 'Main', onPhoto: true),
                ),
              ),
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: 'Remove photo ${index + 1}',
                child: InkResponse(
                  onTap: onRemove,
                  radius: 22,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: context.patra.photoScrim,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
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

class _EmptyTile extends StatelessWidget {
  /// The tile right after the last photo: shown stronger, as the next step.
  final bool isNext;
  final VoidCallback? onTap;

  const _EmptyTile({required this.isNext, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: 'Add photo',
      child: Material(
        color: isNext ? colors.primaryContainer : colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: BorderSide(
            color: isNext ? colors.primary : colors.outlineVariant,
            width: isNext ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Icon(
              Icons.add_rounded,
              size: AppSizes.iconLg,
              color: isNext ? colors.primary : context.patra.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}
