import 'package:flutter/material.dart';

import '../core/utils/date_utils.dart';

/// Medicine forms matching the `public.medicines.type` check constraint.
enum MedicineType {
  tablet('tablet', 'Tablet', 'tablet(s)', Icons.medication_outlined),
  capsule('capsule', 'Capsule', 'capsule(s)', Icons.medication),
  syrup('syrup', 'Syrup', 'ml', Icons.local_drink_outlined),
  injection('injection', 'Injection', 'dose(s)', Icons.vaccines_outlined),
  drops('drops', 'Drops', 'drop(s)', Icons.water_drop_outlined),
  cream('cream', 'Cream', 'application(s)', Icons.healing_outlined);

  const MedicineType(this.dbValue, this.label, this.stockUnit, this.icon);

  final String dbValue;
  final String label;
  final String stockUnit;
  final IconData icon;

  static MedicineType fromDb(String value) {
    return MedicineType.values.firstWhere(
      (t) => t.dbValue == value,
      orElse: () => MedicineType.tablet,
    );
  }
}

/// Lifecycle bucket for organizing medicines on the Medicines screen.
enum MedicineCourseStatus {
  active('Active'),
  upcoming('Upcoming'),
  completed('Completed'),
  archived('Archived');

  const MedicineCourseStatus(this.label);

  final String label;
}

/// Immutable medicine course matching `public.medicines`.
@immutable
class Medicine {
  const Medicine({
    required this.id,
    required this.userId,
    this.prescriptionId,
    required this.name,
    this.genericName,
    required this.dosage,
    required this.type,
    required this.startDate,
    this.endDate,
    this.instructions,
    this.doctorName,
    this.imagePath,
    this.isArchived = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String? prescriptionId;
  final String name;
  final String? genericName;
  final String dosage;
  final MedicineType type;
  final DateTime startDate;
  final DateTime? endDate;
  final String? instructions;
  final String? doctorName;
  final String? imagePath;
  final bool isArchived;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Evaluates whether the medicine is active, upcoming, completed, or archived.
  MedicineCourseStatus statusOn(DateTime date) {
    if (isArchived) return MedicineCourseStatus.archived;
    final day = AppDateUtils.dateOnly(date);
    final start = AppDateUtils.dateOnly(startDate);
    if (day.isBefore(start)) return MedicineCourseStatus.upcoming;
    if (endDate != null && day.isAfter(AppDateUtils.dateOnly(endDate!))) {
      return MedicineCourseStatus.completed;
    }
    return MedicineCourseStatus.active;
  }

  factory Medicine.fromJson(Map<String, dynamic> json) {
    final endRaw = json['end_date'] as String?;
    return Medicine(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      prescriptionId: json['prescription_id'] as String?,
      name: json['name'] as String,
      genericName: json['generic_name'] as String?,
      dosage: json['dosage'] as String,
      type: MedicineType.fromDb(json['type'] as String),
      startDate: AppDateUtils.parseIsoDate(json['start_date'] as String),
      endDate: endRaw == null ? null : AppDateUtils.parseIsoDate(endRaw),
      instructions: json['instructions'] as String?,
      doctorName: json['doctor_name'] as String?,
      imagePath: json['image_path'] as String?,
      isArchived: (json['is_archived'] as bool?) ?? false,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'prescription_id': prescriptionId,
      'name': name,
      'generic_name': genericName,
      'dosage': dosage,
      'type': type.dbValue,
      'start_date': AppDateUtils.toIsoDate(startDate),
      'end_date': endDate == null ? null : AppDateUtils.toIsoDate(endDate!),
      'instructions': instructions,
      'doctor_name': doctorName,
      'image_path': imagePath,
      'is_archived': isArchived,
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Medicine copyWith({
    String? id,
    String? userId,
    String? prescriptionId,
    bool clearPrescriptionId = false,
    String? name,
    String? genericName,
    bool clearGenericName = false,
    String? dosage,
    MedicineType? type,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? instructions,
    bool clearInstructions = false,
    String? doctorName,
    bool clearDoctorName = false,
    String? imagePath,
    bool clearImagePath = false,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      prescriptionId: clearPrescriptionId
          ? null
          : (prescriptionId ?? this.prescriptionId),
      name: name ?? this.name,
      genericName: clearGenericName ? null : (genericName ?? this.genericName),
      dosage: dosage ?? this.dosage,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      instructions: clearInstructions
          ? null
          : (instructions ?? this.instructions),
      doctorName: clearDoctorName ? null : (doctorName ?? this.doctorName),
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseDateTime(Object? raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }
}
