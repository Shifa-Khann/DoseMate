import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/errors/app_failure.dart';
import '../core/errors/supabase_error_mapper.dart';

/// Private Supabase Storage buckets created by the database migration.
enum StorageBucket {
  prescriptions('prescriptions', 5 * 1024 * 1024),
  medicineImages('medicine-images', 5 * 1024 * 1024),
  avatars('avatars', 2 * 1024 * 1024);

  const StorageBucket(this.bucketId, this.maxBytes);

  final String bucketId;
  final int maxBytes;
}

class _CachedSignedUrl {
  const _CachedSignedUrl(this.url, this.expiresAt);
  final String url;
  final DateTime expiresAt;
}

/// Handles picking, compressing, uploading, and signing private storage files.
///
/// Files are always stored under `{user_id}/{uuid}.jpg` in private buckets and
/// shown with short-lived signed URLs.
class StorageService {
  StorageService(this._client, {ImagePicker? picker, Uuid? uuid})
    : _picker = picker ?? ImagePicker(),
      _uuid = uuid ?? const Uuid();

  static const int _signedUrlTtlSeconds = 3600;

  final SupabaseClient _client;
  final ImagePicker _picker;
  final Uuid _uuid;
  final Map<String, _CachedSignedUrl> _signedUrlCache = {};

  /// Picks an image from camera or gallery and compresses it to JPEG bytes.
  ///
  /// Returns `null` if the user cancels the picker.
  Future<Uint8List?> pickAndCompressImage({
    required ImageSource source,
    required StorageBucket bucket,
  }) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return null;

      final originalBytes = await file.readAsBytes();
      Uint8List bytes = originalBytes;

      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS)) {
        bytes = await _compressBytes(originalBytes, quality: 80);
        if (bytes.length > bucket.maxBytes) {
          bytes = await _compressBytes(originalBytes, quality: 55);
        }
      }

      if (bytes.length > bucket.maxBytes) {
        final limitMb = bucket.maxBytes ~/ (1024 * 1024);
        throw AppFailure(
          'This photo is still larger than $limitMb MB. Please choose a smaller image.',
          code: 'file_too_large',
        );
      }
      return bytes;
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<Uint8List> _compressBytes(
    Uint8List input, {
    required int quality,
  }) async {
    final result = await FlutterImageCompress.compressWithList(
      input,
      minWidth: 1280,
      minHeight: 1280,
      quality: quality,
      format: CompressFormat.jpeg,
    );
    return result.isEmpty ? input : result;
  }

  /// Uploads JPEG bytes to `{user_id}/{uuid}.jpg` inside the private [bucket].
  Future<String> uploadJpeg({
    required StorageBucket bucket,
    required Uint8List bytes,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AppFailure(
        'Please sign in before uploading photos.',
        code: 'unauthenticated',
      );
    }
    if (bytes.length > bucket.maxBytes) {
      final limitMb = bucket.maxBytes ~/ (1024 * 1024);
      throw AppFailure(
        'This photo exceeds the $limitMb MB limit.',
        code: 'file_too_large',
      );
    }

    final path = '$userId/${_uuid.v4()}.jpg';
    try {
      await _client.storage
          .from(bucket.bucketId)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: false,
            ),
          );
      return path;
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Returns a short-lived signed URL for [path], reusing cached valid URLs.
  Future<String> createSignedUrl({
    required StorageBucket bucket,
    required String path,
  }) async {
    final cacheKey = '${bucket.bucketId}:$path';
    final cached = _signedUrlCache[cacheKey];
    if (cached != null &&
        cached.expiresAt.isAfter(
          DateTime.now().add(const Duration(minutes: 5)),
        )) {
      return cached.url;
    }

    try {
      final url = await _client.storage
          .from(bucket.bucketId)
          .createSignedUrl(path, _signedUrlTtlSeconds);
      _signedUrlCache[cacheKey] = _CachedSignedUrl(
        url,
        DateTime.now().add(const Duration(seconds: _signedUrlTtlSeconds)),
      );
      return url;
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Deletes a stored object and removes its cached signed URL.
  Future<void> remove({
    required StorageBucket bucket,
    required String path,
  }) async {
    _signedUrlCache.remove('${bucket.bucketId}:$path');
    try {
      await _client.storage.from(bucket.bucketId).remove([path]);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Clears cached signed URLs (for example on sign-out).
  void clearCache() {
    _signedUrlCache.clear();
  }
}
