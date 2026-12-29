import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'browser_photo_picker_stub.dart'
    if (dart.library.html) 'browser_photo_picker_web.dart'
    as browser_photo_picker;

/// Resultat d'un picking de photo (web ou natif).
class PickedPhoto {
  const PickedPhoto({
    required this.bytes,
    required this.dataUrl,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String dataUrl;
  final String fileName;
  final String mimeType;

  int get sizeKb => (bytes.lengthInBytes / 1024).round();
}

/// Ouvre le selecteur d'image natif et retourne un PickedPhoto.
///
/// Retourne `null` si l'utilisateur annule. Lance une exception si le fichier
/// depasse `maxSizeBytes` (defaut 2 MB) pour eviter de stocker des photos
/// gigantesques en base.
class PhotoPicker {
  /// Limite par defaut (2 MB) : assez souple pour une photo de profil,
  /// mais compatible avec l'envoi JSON en data URL.
  static const int defaultMaxBytes = 2 * 1024 * 1024;

  final _imagePicker = ImagePicker();

  Future<PickedPhoto?> pick({int maxBytes = defaultMaxBytes}) async {
    if (kIsWeb) {
      return _pickForWeb(maxBytes: maxBytes);
    }

    Object? imagePickerError;
    try {
      final picked = await _pickWithImagePicker(maxBytes: maxBytes);
      if (picked != null) return picked;
      return null;
    } catch (error) {
      imagePickerError = error;
    }

    try {
      final picked = await _pickWithFilePicker(maxBytes: maxBytes);
      if (picked != null) return picked;
    } catch (error) {
      throw PhotoPickerException(
        'Sélection impossible. Galerie: ${_cleanPickerError(imagePickerError)}. Fichier: ${_cleanPickerError(error)}',
      );
    }

    throw PhotoPickerException(
      'Sélection impossible. Galerie: ${_cleanPickerError(imagePickerError)}.',
    );
  }

  Future<PickedPhoto?> _pickForWeb({required int maxBytes}) async {
    try {
      final file = await browser_photo_picker.pickBrowserPhoto();
      if (file == null) return null;
      return _buildPickedPhoto(
        bytes: file.bytes,
        fileName: file.fileName,
        mimeType: file.mimeType,
        maxBytes: maxBytes,
      );
    } catch (error) {
      throw PhotoPickerException(
        'Sélection impossible. Autorisez Chrome à ouvrir vos photos puis réessayez. Détail: ${_cleanPickerError(error)}',
      );
    }
  }

  Future<PickedPhoto?> _pickWithImagePicker({required int maxBytes}) async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 82,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return _buildPickedPhoto(
      bytes: bytes,
      fileName: file.name,
      mimeType: file.mimeType,
      maxBytes: maxBytes,
    );
  }

  Future<PickedPhoto?> _pickWithFilePicker({required int maxBytes}) async {
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
        allowMultiple: false,
      );
    } catch (error) {
      throw PhotoPickerException(
        'Le sélecteur de fichier ne peut pas s’ouvrir: ${_cleanPickerError(error)}',
      );
    }
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final bytes = file.bytes;
    return _buildPickedPhoto(
      bytes: bytes,
      fileName: file.name,
      mimeType: null,
      extension: _extensionFromPlatformFile(file),
      maxBytes: maxBytes,
    );
  }

  PickedPhoto _buildPickedPhoto({
    required Uint8List? bytes,
    required String fileName,
    required String? mimeType,
    required int maxBytes,
    String? extension,
  }) {
    if (bytes == null || bytes.isEmpty) {
      throw const PhotoPickerException(
        'Impossible de lire le fichier sélectionné.',
      );
    }
    if (bytes.lengthInBytes > maxBytes) {
      final limitKb = (maxBytes / 1024).round();
      final fileKb = (bytes.lengthInBytes / 1024).round();
      throw PhotoPickerException(
        'Photo trop volumineuse : $fileKb Ko (max $limitKb Ko). Réduisez la qualité ou choisissez une image plus légère.',
      );
    }
    final ext = extension ?? _extensionFromFileName(fileName, mimeType);
    if (!_isSupportedExtension(ext)) {
      throw const PhotoPickerException(
        'Format non supporte. Choisissez une image JPG, PNG ou WebP.',
      );
    }
    final mime = _mimeFromExtension(ext, fallback: mimeType);
    final b64 = base64Encode(bytes);
    return PickedPhoto(
      bytes: bytes,
      dataUrl: 'data:$mime;base64,$b64',
      fileName: fileName,
      mimeType: mime,
    );
  }

  static String _mimeFromExtension(String ext, {String? fallback}) {
    if (fallback != null && fallback.startsWith('image/')) return fallback;
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  static String _extensionFromPlatformFile(PlatformFile file) {
    final direct = (file.extension ?? '').toLowerCase().trim();
    if (direct.isNotEmpty) return direct;
    return _extensionFromFileName(file.name, null);
  }

  static String _extensionFromFileName(String fileName, String? mimeType) {
    final mime = (mimeType ?? '').toLowerCase();
    if (mime == 'image/jpeg') return 'jpg';
    if (mime == 'image/png') return 'png';
    if (mime == 'image/webp') return 'webp';
    final name = fileName.toLowerCase();
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1);
  }

  static bool _isSupportedExtension(String ext) {
    return ext == 'jpg' || ext == 'jpeg' || ext == 'png' || ext == 'webp';
  }

  static String _cleanPickerError(Object? error) {
    if (error == null) return 'non disponible';
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    if (raw.isEmpty) return 'erreur inconnue';
    return raw.length > 160 ? '${raw.substring(0, 160)}...' : raw;
  }
}

class PhotoPickerException implements Exception {
  const PhotoPickerException(this.message);
  final String message;

  @override
  String toString() => message;
}
