import 'package:flutter/foundation.dart';

import '../core/utils/date_utils.dart';

/// Immutable prescription record matching `public.prescriptions`.
@immutable
class Prescription {
  const Prescription({
    required this.id,
    required this.userId,
    required this.imagePath,
    this.prescriptionDate,
    this.doctorName,
    this.doctorDetails,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String imagePath;
  final DateTime? prescriptionDate;
  final String? doctorName;
  final String? doctorDetails;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Prescription.fromJson(Map<String, dynamic> json) {
    final dateRaw = json['prescription_date'] as String?;
    return Prescription(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      imagePath: json['image_path'] as String,
      prescriptionDate: dateRaw == null
          ? null
          : AppDateUtils.parseIsoDate(dateRaw),
      doctorName: json['doctor_name'] as String?,
      doctorDetails: json['doctor_details'] as String?,
      notes: json['notes'] as String?,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'image_path': imagePath,
      'prescription_date': prescriptionDate == null
          ? null
          : AppDateUtils.toIsoDate(prescriptionDate!),
      'doctor_name': doctorName,
      'doctor_details': doctorDetails,
      'notes': notes,
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Prescription copyWith({
    String? id,
    String? userId,
    String? imagePath,
    DateTime? prescriptionDate,
    bool clearPrescriptionDate = false,
    String? doctorName,
    bool clearDoctorName = false,
    String? doctorDetails,
    bool clearDoctorDetails = false,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Prescription(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      imagePath: imagePath ?? this.imagePath,
      prescriptionDate: clearPrescriptionDate
          ? null
          : (prescriptionDate ?? this.prescriptionDate),
      doctorName: clearDoctorName ? null : (doctorName ?? this.doctorName),
      doctorDetails: clearDoctorDetails
          ? null
          : (doctorDetails ?? this.doctorDetails),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseDateTime(Object? raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }
}
