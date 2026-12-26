import 'package:flutter/foundation.dart';

import '../core/utils/date_utils.dart';

/// Immutable stock record matching `public.medicine_stock`.
///
/// When a medicine has no stock row, stock tracking is disabled for it.
@immutable
class MedicineStock {
  const MedicineStock({
    required this.medicineId,
    required this.userId,
    required this.quantity,
    required this.minQuantity,
    this.expiryDate,
    this.updatedAt,
  });

  final String medicineId;
  final String userId;
  final double quantity;
  final double minQuantity;
  final DateTime? expiryDate;
  final DateTime? updatedAt;

  bool get isOutOfStock => quantity <= 0;
  bool get isLowStock => !isOutOfStock && quantity <= minQuantity;

  bool isExpired({DateTime? now}) {
    if (expiryDate == null) return false;
    final today = AppDateUtils.dateOnly(now ?? DateTime.now());
    return AppDateUtils.dateOnly(expiryDate!).isBefore(today);
  }

  bool isExpiringWithin(int days, {DateTime? now}) {
    if (expiryDate == null) return false;
    final today = AppDateUtils.dateOnly(now ?? DateTime.now());
    final diff = AppDateUtils.daysBetween(today, expiryDate!);
    return diff >= 0 && diff <= days;
  }

  factory MedicineStock.fromJson(Map<String, dynamic> json) {
    final expiryRaw = json['expiry_date'] as String?;
    return MedicineStock(
      medicineId: json['medicine_id'] as String,
      userId: json['user_id'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      minQuantity: (json['min_quantity'] as num).toDouble(),
      expiryDate: expiryRaw == null
          ? null
          : AppDateUtils.parseIsoDate(expiryRaw),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'medicine_id': medicineId,
      'user_id': userId,
      'quantity': quantity,
      'min_quantity': minQuantity,
      'expiry_date': expiryDate == null
          ? null
          : AppDateUtils.toIsoDate(expiryDate!),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  MedicineStock copyWith({
    String? medicineId,
    String? userId,
    double? quantity,
    double? minQuantity,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    DateTime? updatedAt,
  }) {
    return MedicineStock(
      medicineId: medicineId ?? this.medicineId,
      userId: userId ?? this.userId,
      quantity: quantity ?? this.quantity,
      minQuantity: minQuantity ?? this.minQuantity,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
