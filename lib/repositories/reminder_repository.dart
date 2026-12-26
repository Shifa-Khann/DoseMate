import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';
import '../models/reminder.dart';

/// Reads reminders and updates them exclusively through `sync_reminders`.
class ReminderRepository {
  ReminderRepository(this._client);

  final SupabaseClient _client;

  Future<List<Reminder>> fetchReminders({bool activeOnly = true}) async {
    try {
      var query = _client.from('reminders').select();
      if (activeOnly) {
        query = query.isFilter('valid_to', null);
      }
      final rows = await query.order('reminder_time', ascending: true);
      return rows.map<Reminder>((row) => Reminder.fromJson(row)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<List<Reminder>> fetchForMedicine(
    String medicineId, {
    bool activeOnly = true,
  }) async {
    try {
      var query = _client
          .from('reminders')
          .select()
          .eq('medicine_id', medicineId);
      if (activeOnly) {
        query = query.isFilter('valid_to', null);
      }
      final rows = await query.order('reminder_time', ascending: true);
      return rows.map<Reminder>((row) => Reminder.fromJson(row)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Replaces a medicine's active reminders atomically in Postgres.
  ///
  /// Changed rows are closed via `valid_to` so historical adherence is stable.
  Future<List<Reminder>> syncReminders({
    required String medicineId,
    required List<ReminderDraft> reminders,
  }) async {
    try {
      final result = await _client.rpc(
        'sync_reminders',
        params: {
          'p_medicine_id': medicineId,
          'p_reminders': reminders.map((r) => r.toJson()).toList(),
        },
      );
      if (result is List) {
        return result
            .map<Reminder>(
              (row) => Reminder.fromJson(Map<String, dynamic>.from(row as Map)),
            )
            .toList();
      }
      return const [];
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
