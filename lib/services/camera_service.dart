import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// Service for camera and gallery image acquisition.
class CameraService {
  final ImagePicker _picker = ImagePicker();

  /// Take a photo with the camera.
  /// Returns the saved File, or null if cancelled.
  Future<File?> takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.rear,
      );

      if (photo == null) return null;
      return await _saveToAppDirectory(File(photo.path));
    } catch (e) {
      throw Exception('Error al tomar foto: $e');
    }
  }

  /// Pick an image from the gallery.
  /// Returns the saved File, or null if cancelled.
  Future<File?> pickFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return null;
      return await _saveToAppDirectory(File(image.path));
    } catch (e) {
      throw Exception('Error al seleccionar imagen: $e');
    }
  }

  /// Save image to app's private directory for persistence and security.
  Future<File> saveImage(File sourceFile) => _saveToAppDirectory(sourceFile);

  Future<File> _saveToAppDirectory(File sourceFile) async {
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory(path.join(appDir.path, 'uvilla_images'));

    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final fileName = 'uvilla_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final savedFile = await sourceFile.copy(
      path.join(imagesDir.path, fileName),
    );

    return savedFile;
  }
}
