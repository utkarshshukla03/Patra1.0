import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloudinary_public/cloudinary_public.dart';

import '../utils/api_logger.dart';

/// Image uploads to Cloudinary through an unsigned upload preset.
///
/// The cloud name and preset are public by design (unsigned uploads). Never
/// put the Cloudinary API secret in the app. In the Cloudinary console,
/// restrict the `patra_dating_app` preset (allowed formats, max file size,
/// fixed folder) so it can't be abused.
///
/// Every image goes in a folder named after its owner, so the server can
/// delete all of someone's images when their account is deleted
/// (functions/account_cleanup.js). Keep the folders in sync with it.
class CloudinaryService {
  static const String _cloudName = 'dugh2jryo';
  static const String _uploadPreset = 'patra_dating_app';
  static const String _rootFolder = 'patra_dating_app';

  /// Profile photos of [uid]. Older photos are in the shared
  /// `profile_images` folder.
  static String profileFolder(String uid) => 'users/$uid/profile';

  /// Story images of [uid].
  static String storyFolder(String uid) => 'stories/$uid';

  final CloudinaryPublic _cloudinary =
      CloudinaryPublic(_cloudName, _uploadPreset);

  /// Upload an image picked with image_picker. Works on web and mobile.
  /// Returns the secure URL, or null if the upload failed.
  Future<String?> uploadImageFromXFile(
    XFile imageFile, {
    required String folder,
    String? publicId,
  }) async {
    try {
      final CloudinaryFile file;
      // Web has no file paths, and images built in memory (an edited story,
      // for example) have none either: upload their bytes instead.
      if (kIsWeb || imageFile.path.isEmpty) {
        final Uint8List bytes = await imageFile.readAsBytes();
        file = CloudinaryFile.fromBytesData(
          bytes,
          identifier: imageFile.name.isNotEmpty ? imageFile.name : 'upload.jpg',
          folder: '$_rootFolder/$folder',
          publicId: publicId,
        );
      } else {
        file = CloudinaryFile.fromFile(
          imageFile.path,
          folder: '$_rootFolder/$folder',
          publicId: publicId,
        );
      }
      final CloudinaryResponse response = await ApiLogger.track(
        'Cloudinary',
        'upload',
        () => _cloudinary.uploadFile(file),
        request: {
          'file': imageFile.name,
          'folder': '$_rootFolder/$folder',
          if (publicId != null) 'publicId': publicId,
        },
        describeResult: (r) => {
          'publicId': r.publicId,
          'secureUrl': r.secureUrl,
        },
      );
      return response.secureUrl;
    } catch (e) {
      print('Error uploading image to Cloudinary: $e');
      return null;
    }
  }

  /// Mobile-only convenience for code that already has a [File].
  Future<String?> uploadImage(File imageFile, {required String folder}) =>
      uploadImageFromXFile(XFile(imageFile.path), folder: folder);

  /// Uploads in parallel and returns the URLs that succeeded, in order.
  Future<List<String>> uploadMultipleImagesFromXFiles(
    List<XFile> imageFiles, {
    required String folder,
  }) async {
    final urls = await Future.wait(
      imageFiles.map((file) => uploadImageFromXFile(file, folder: folder)),
    );
    return urls.whereType<String>().toList();
  }
}
