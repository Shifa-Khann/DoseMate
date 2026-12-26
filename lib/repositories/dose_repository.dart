import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';
import '../core/utils/date_utils.dart';
import '../models/dose_log.dart';

/// Reads `dose_logs` and mutates exclusively via `log_dose` and `undo_dose`.
class DoseRepository {
  DoseRepository(this._client);

  final SupabaseClient _client;

  Future<List<DoseLog>> fetchLogsInRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final rows = await _client
          .from('dose_logs')
          .select()
          .gte('scheduled_date', AppDateUtils.toIsoDate(startDate))
          .lte('scheduled_date', AppDateUtils.toIsoDate(endDate))
          .order('scheduled_at', ascending: true);
      return rows.map<DoseLog>((row) => DoseLog.fromJson(row)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Calls the transactional, idempotent `log_dose` RPC function.
  Future<DoseLog> logDose({
    required String reminderId,
    required DateTime scheduledDate,
    required DateTime scheduledAt,
    required DoseLogStatus status,
    DateTime? takenAt,
  }) async {
    try {
      final row = await _client.rpc(
        'log_dose',
        params: {
          'p_reminder_id': reminderId,
          'p_scheduled_date': AppDateUtils.toIsoDate(scheduledDate),
          'p_scheduled_at': scheduledAt.toUtc().toIso8601String(),
          'p_status': status.dbValue,
          'p_taken_at': (takenAt ?? DateTime.now()).toUtc().toIso8601String(),
        },
      );
      return DoseLog.fromJson(Map<String, dynamic>.from(row as Map));
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Calls `undo_dose` RPC to delete the log and restore deducted stock.
  Future<void> undoDose({
    required String reminderId,
    required DateTime scheduledDate,
  }) async {
    try {
      await _client.rpc(
        'undo_dose',
        params: {
          'p_reminder_id': reminderId,
          'p_scheduled_date': AppDateUtils.toIsoDate(scheduledDate),
        },
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
