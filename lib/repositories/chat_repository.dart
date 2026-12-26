import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';
import '../models/chat_message.dart';

/// Reads `public.ai_conversations` history for the signed-in user.
class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  Future<List<ChatMessage>> fetchHistory({int limit = 50}) async {
    try {
      final rows = await _client
          .from('ai_conversations')
          .select()
          .order('created_at', ascending: true)
          .limit(limit);
      return rows.map<ChatMessage>((r) => ChatMessage.fromJson(r)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
