import 'package:flutter/foundation.dart';

import '../core/utils/date_utils.dart';

/// Immutable user profile matching `public.profiles`.
///
/// Email comes from Supabase Auth, not this table.
@immutable
class Profile {
  const Profile({
    required this.id,
    required this.name,
    this.dateOfBirth,
    this.avatarPath,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime? dateOfBirth;
  final String? avatarPath;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Age calculated from [dateOfBirth] relative to [now] (or today).
  int? age({DateTime? now}) {
    final dob = dateOfBirth;
    if (dob == null) return null;
    final ref = AppDateUtils.dateOnly(now ?? DateTime.now());
    var years = ref.year - dob.year;
    final hadBirthdayThisYear =
        ref.month > dob.month || (ref.month == dob.month && ref.day >= dob.day);
    if (!hadBirthdayThisYear) years -= 1;
    return years < 0 ? 0 : years;
  }

  factory Profile.fromJson(Map<String, dynamic> json) {
    final dobRaw = json['date_of_birth'] as String?;
    return Profile(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? '',
      dateOfBirth: dobRaw == null ? null : AppDateUtils.parseIsoDate(dobRaw),
      avatarPath: json['avatar_path'] as String?,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'date_of_birth': dateOfBirth == null
          ? null
          : AppDateUtils.toIsoDate(dateOfBirth!),
      'avatar_path': avatarPath,
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Profile copyWith({
    String? id,
    String? name,
    DateTime? dateOfBirth,
    bool clearDateOfBirth = false,
    String? avatarPath,
    bool clearAvatarPath = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Profile(
      id: id ?? this.id,
      name: name ?? this.name,
      dateOfBirth: clearDateOfBirth ? null : (dateOfBirth ?? this.dateOfBirth),
      avatarPath: clearAvatarPath ? null : (avatarPath ?? this.avatarPath),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseDateTime(Object? raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }
}
