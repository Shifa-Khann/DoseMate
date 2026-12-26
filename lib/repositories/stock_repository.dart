import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';
import '../core/utils/date_utils.dart';
import '../models/medicine_stock.dart';

/// Reads and writes optional stock records in `public.medicine_stock`.
class StockRepository {
  StockRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, MedicineStock>> fetchAllByMedicine() async {
    try {
      final rows = await _client.from('medicine_stock').select();
      final map = <String, MedicineStock>{};
      for (final row in rows) {
        final stock = MedicineStock.fromJson(row);
        map[stock.medicineId] = stock;
      }
      return map;
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<MedicineStock> upsertStock({
    required String medicineId,
    required double quantity,
    required double minQuantity,
    required DateTime? expiryDate,
  }) async {
    try {
      final row = await _client
          .from('medicine_stock')
          .upsert({
            'medicine_id': medicineId,
            'quantity': quantity,
            'min_quantity': minQuantity,
            'expiry_date': expiryDate == null
                ? null
                : AppDateUtils.toIsoDate(expiryDate),
          }, onConflict: 'medicine_id')
          .select()
          .single();
      return MedicineStock.fromJson(row);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> deleteStock(String medicineId) async {
    try {
      await _client
          .from('medicine_stock')
          .delete()
          .eq('medicine_id', medicineId);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
