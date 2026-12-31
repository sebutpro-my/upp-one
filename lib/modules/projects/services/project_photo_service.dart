// UPP ONE — Fasa 5. Site photos in a private bucket guarded by storage RLS.
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import 'project_photo_resizer.dart';

class ProjectPhotoException implements Exception {
  final String message;
  const ProjectPhotoException(this.message);
}

abstract class ProjectPhotoService {
  const ProjectPhotoService();

  /// Returns resized JPEG images, or an empty list when nothing was chosen.
  Future<List<Uint8List>> pick({required int limit});
  Future<void> upload(String path, Uint8List jpeg);
  Future<Uint8List> download(String path);
  Future<void> delete(String path);
}

class SupabaseProjectPhotoService extends ProjectPhotoService {
  const SupabaseProjectPhotoService();

  static const bucket = 'upp-project-photos';
  static const maxSourceBytes = 40 * 1024 * 1024;
  static const maxUploadBytes = 3 * 1024 * 1024;
  static const _images = XTypeGroup(
    label: 'Gambar',
    mimeTypes: ['image/jpeg', 'image/png', 'image/heic', 'image/webp'],
    uniformTypeIdentifiers: ['public.image'],
    webWildCards: ['image/*'],
  );

  StorageFileApi get _storage =>
      SupabaseService.client.storage.from(bucket);

  @override
  Future<List<Uint8List>> pick({required int limit}) async {
    final files = await openFiles(acceptedTypeGroups: const [_images]);
    if (files.length > limit) {
      throw ProjectPhotoException('Pilih paling banyak $limit gambar lagi.');
    }
    final result = <Uint8List>[];
    for (final file in files) {
      if (await file.length() > maxSourceBytes) {
        throw const ProjectPhotoException('Fail gambar terlalu besar.');
      }
      final Uint8List jpeg;
      try {
        // Re-encoding also drops hidden data such as the GPS position.
        jpeg = await resizeProjectPhoto(await file.readAsBytes());
      } catch (_) {
        throw const ProjectPhotoException(
            'Gambar tidak dapat dibaca. Cuba gambar lain.');
      }
      if (jpeg.isEmpty || jpeg.lengthInBytes > maxUploadBytes) {
        throw const ProjectPhotoException('Gambar tidak dapat dikecilkan.');
      }
      result.add(jpeg);
    }
    return result;
  }

  @override
  Future<void> upload(String path, Uint8List jpeg) async {
    await _storage.uploadBinary(path, jpeg,
        fileOptions: const FileOptions(contentType: 'image/jpeg'));
  }

  @override
  Future<Uint8List> download(String path) => _storage.download(path);

  @override
  Future<void> delete(String path) async {
    await _storage.remove([path]);
  }
}
