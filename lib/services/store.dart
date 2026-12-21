import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models.dart';
import 'notifications.dart';

class Store extends ChangeNotifier {
  SupabaseClient get db => Supabase.instance.client;
  List<Medicine> medicines = [];
  Map<String, String> logs = {}; // dose key -> taken / skipped
  bool loading = true;
  String? error;

  Future<void> load() async {
    try {
      final meds = await db.from('medicines').select().order('name');
      final since = DateTime.now().subtract(const Duration(days: 91));
      final rows = await db
          .from('dose_logs')
          .select()
          .gte('scheduled_at', since.toUtc().toIso8601String())
          .order('scheduled_at', ascending: false);
      medicines = meds.map(Medicine.fromMap).toList();
      logs = {
        for (final r in rows)
          '${r['medicine_id']}|${DateTime.parse(r['scheduled_at']).millisecondsSinceEpoch}':
              r['status'] as String
      };
      error = null;
    } catch (e) {
      error = 'Could not load your medicines. Pull down to retry.';
    }
    loading = false;
    notifyListeners();
    if (error == null) {
      try {
        await Notifications.sync(medicines, logs);
      } catch (e) {
        debugPrint('Reminder sync failed: $e');
      }
    }
  }

  List<Dose> dosesOn(DateTime day) =>
      medicines.expand((m) => m.dosesOn(day)).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  Future<void> save(Medicine m) async {
    if (m.id == null) {
      await db.from('medicines').insert(m.toMap());
    } else {
      await db.from('medicines').update(m.toMap()).eq('id', m.id!);
    }
    await load();
  }

  Future<void> delete(Medicine m) async {
    await db.from('medicines').delete().eq('id', m.id!);
    await load();
  }

  Future<void> log(Dose d, String status) async {
    await db.from('dose_logs').upsert({
      'medicine_id': d.medicine.id,
      'scheduled_at': d.at.toUtc().toIso8601String(),
      'status': status,
    }, onConflict: 'medicine_id,scheduled_at');
    await load();
  }

  Future<void> signOut() async {
    await Notifications.cancelAll();
    medicines = [];
    logs = {};
    loading = true;
    await db.auth.signOut();
  }
}
