import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_failure.dart';
import '../core/errors/supabase_error_mapper.dart';
import '../core/utils/date_utils.dart';
import '../models/profile.dart';
import '../services/storage_service.dart';

/// Reads and updates the signed-in user's profile and private avatar image.
class ProfileRepository {
  ProfileRepository(this._client, this._storage);

  final SupabaseClient _client;
  final StorageService _storage;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AppFailure(
        'Please sign in to view your profile.',
        code: 'unauthenticated',
      );
    }
    return userId;
  }

  Future<Profile> fetchMyProfile() async {
    final userId = _requireUserId();
    try {
      final data = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();
      return Profile.fromJson(data);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<Profile> updateMyProfile({
    required String name,
    required DateTime? dateOfBirth,
    String? avatarPath,
    bool updateAvatarPath = false,
  }) async {
    final userId = _requireUserId();
    try {
      final payload = <String, dynamic>{
        'name': name.trim(),
        'date_of_birth': dateOfBirth == null
            ? null
            : AppDateUtils.toIsoDate(dateOfBirth),
        if (updateAvatarPath) 'avatar_path': avatarPath,
      };
      final data = await _client
          .from('profiles')
          .update(payload)
          .eq('id', userId)
          .select()
          .single();
      return Profile.fromJson(data);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<String> uploadAvatar(Uint8List jpegBytes) {
    return _storage.uploadJpeg(bucket: StorageBucket.avatars, bytes: jpegBytes);
  }

  Future<void> removeAvatar(String path) {
    return _storage.remove(bucket: StorageBucket.avatars, path: path);
  }

  Future<String> getSignedAvatarUrl(String path) {
    return _storage.createSignedUrl(bucket: StorageBucket.avatars, path: path);
  }

  void clearUrlCache() => _storage.clearCache();
}
