import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/errors/app_failure.dart';
import '../models/profile.dart';
import '../repositories/profile_repository.dart';
import '../services/storage_service.dart';

/// Loads and updates the signed-in user's profile and avatar image.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository, this._storage);

  final ProfileRepository _repository;
  final StorageService _storage;

  Profile? _profile;
  String? _signedAvatarUrl;
  bool _isLoading = false;
  bool _isSaving = false;
  AppFailure? _error;

  Profile? get profile => _profile;
  String? get signedAvatarUrl => _signedAvatarUrl;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  AppFailure? get error => _error;

  Future<void> loadProfile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await _repository.fetchMyProfile();
      _profile = fetched;
      _signedAvatarUrl = await _resolveAvatarUrl(fetched.avatarPath);
    } on AppFailure catch (failure) {
      _error = failure;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Uint8List?> pickAvatar(ImageSource source) async {
    try {
      return await _storage.pickAndCompressImage(
        source: source,
        bucket: StorageBucket.avatars,
      );
    } on AppFailure catch (failure) {
      _error = failure;
      notifyListeners();
      return null;
    }
  }

  Future<bool> saveProfile({
    required String name,
    required DateTime? dateOfBirth,
    Uint8List? newAvatarBytes,
    bool removeAvatar = false,
  }) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    final previousAvatarPath = _profile?.avatarPath;
    String? uploadedPath;

    try {
      String? targetPath = previousAvatarPath;
      var updateAvatarPath = false;

      if (removeAvatar) {
        targetPath = null;
        updateAvatarPath = true;
      } else if (newAvatarBytes != null) {
        uploadedPath = await _repository.uploadAvatar(newAvatarBytes);
        targetPath = uploadedPath;
        updateAvatarPath = true;
      }

      final updated = await _repository.updateMyProfile(
        name: name,
        dateOfBirth: dateOfBirth,
        avatarPath: targetPath,
        updateAvatarPath: updateAvatarPath,
      );

      if (updateAvatarPath &&
          previousAvatarPath != null &&
          previousAvatarPath != targetPath) {
        try {
          await _repository.removeAvatar(previousAvatarPath);
        } on AppFailure {
          // Best-effort cleanup of replaced avatar file.
        }
      }

      _profile = updated;
      _signedAvatarUrl = await _resolveAvatarUrl(updated.avatarPath);
      return true;
    } on AppFailure catch (failure) {
      if (uploadedPath != null) {
        try {
          await _repository.removeAvatar(uploadedPath);
        } on AppFailure {
          // Best-effort rollback of unreferenced upload.
        }
      }
      _error = failure;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<String?> _resolveAvatarUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await _repository.getSignedAvatarUrl(path);
    } on AppFailure {
      return null;
    }
  }

  void clear() {
    _profile = null;
    _signedAvatarUrl = null;
    _error = null;
    _isLoading = false;
    _isSaving = false;
    _repository.clearUrlCache();
    notifyListeners();
  }
}
