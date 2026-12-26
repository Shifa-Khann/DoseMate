import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_failure.dart';
import '../core/errors/supabase_error_mapper.dart';
import '../models/ai_extras.dart';
import '../models/chat_message.dart';
import '../models/interaction_result.dart';
import '../models/medicine.dart';
import '../models/scan_result.dart';

/// Response returned by the `ai-assistant` Edge Function.
class AssistantReply {
  const AssistantReply({
    required this.response,
    required this.sources,
    required this.hasLabelSource,
    required this.isEmergency,
  });

  final String response;
  final List<ChatSource> sources;
  final bool hasLabelSource;
  final bool isEmergency;
}

/// Calls Supabase Edge Functions for AI features. Never holds Gemini keys.
class AiService {
  AiService(this._client);

  final SupabaseClient _client;

  Future<PrescriptionScanResult> scanPrescription({
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
  }) async {
    final data = await _invoke('scan-prescription', {
      'image_base64': base64Encode(imageBytes),
      'mime_type': mimeType,
    });
    return PrescriptionScanResult.fromJson(data);
  }

  Future<AssistantReply> askAssistant({
    required String message,
    String? medicineName,
    String? genericName,
  }) async {
    final data = await _invoke('ai-assistant', {
      'message': message,
      if (medicineName != null && medicineName.trim().isNotEmpty)
        'medicine_name': medicineName.trim(),
      if (genericName != null && genericName.trim().isNotEmpty)
        'generic_name': genericName.trim(),
    });

    final rawSources = data['sources'];
    final sources = <ChatSource>[];
    if (rawSources is List) {
      for (final s in rawSources) {
        if (s is Map) {
          sources.add(ChatSource.fromJson(Map<String, dynamic>.from(s)));
        }
      }
    }

    return AssistantReply(
      response: (data['response'] as String?) ?? '',
      sources: List.unmodifiable(sources),
      hasLabelSource: (data['has_label_source'] as bool?) ?? false,
      isEmergency: (data['is_emergency'] as bool?) ?? false,
    );
  }

  Future<String> generateWeeklySummary({
    required int taken,
    required int skipped,
    required int missed,
    required int? adherencePercent,
    required int? previousAdherencePercent,
    required List<String> medicines,
  }) async {
    final data = await _invoke('weekly-summary', {
      'taken': taken,
      'skipped': skipped,
      'missed': missed,
      'adherence_percent': adherencePercent,
      'previous_adherence_percent': previousAdherencePercent,
      'medicines': medicines,
    });
    final summary = data['summary'];
    if (summary is! String || summary.trim().isEmpty) {
      throw const AppFailure(
        'Could not generate weekly summary.',
        code: 'invalid_ai_output',
      );
    }
    return summary.trim();
  }

  Future<InteractionResult> checkInteractions(List<Medicine> medicines) async {
    final data = await _invoke('check-interactions', {
      'medicines': medicines
          .map(
            (m) => {
              'name': m.name,
              if (m.genericName != null && m.genericName!.trim().isNotEmpty)
                'generic_name': m.genericName!.trim(),
            },
          )
          .toList(),
    });
    return InteractionResult.fromJson(data);
  }

  Future<ScheduleSuggestionResult> suggestSchedule({
    required String dailyRoutine,
    required String frequency,
    required int doseCount,
    String? instructions,
  }) async {
    final data = await _invoke('suggest-schedule', {
      'daily_routine': dailyRoutine,
      'frequency': frequency,
      'dose_count': doseCount,
      if (instructions != null && instructions.trim().isNotEmpty)
        'instructions': instructions.trim(),
    });
    final validated = ScheduleSuggestionResult.tryParseValidated(
      data,
      expectedCount: doseCount,
    );
    if (validated == null) {
      throw const AppFailure(
        'Could not generate a schedule matching your prescribed dose count.',
        code: 'dose_count_mismatch',
        isRetryable: true,
      );
    }
    return validated;
  }

  Future<VoiceCommandResult> parseVoiceCommand(String transcript) async {
    final data = await _invoke('voice-command', {'transcript': transcript});
    return VoiceCommandResult.fromJson(data);
  }

  Future<PackageRecognitionResult> recognizePackage({
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
  }) async {
    final data = await _invoke('recognize-medicine', {
      'image_base64': base64Encode(imageBytes),
      'mime_type': mimeType,
    });
    return PackageRecognitionResult.fromJson(data);
  }

  Future<Map<String, dynamic>> _invoke(
    String functionName,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _client.functions.invoke(functionName, body: body);
      final data = res.data;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final err = map['error'];
        if (err is Map) {
          final code = (err['code'] as String?) ?? 'ai_error';
          final message =
              (err['message'] as String?) ??
              'Could not complete the AI request.';
          throw AppFailure(message, code: code, isRetryable: true);
        }
        return map;
      }
      throw const AppFailure(
        'Unexpected response from AI service.',
        code: 'invalid_response',
        isRetryable: true,
      );
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] is Map) {
        final err = Map<String, dynamic>.from(details['error'] as Map);
        throw AppFailure(
          (err['message'] as String?) ?? 'AI request failed.',
          code: (err['code'] as String?) ?? 'function_error',
          isRetryable: e.status >= 500,
        );
      }
      if (e.status == 429) {
        throw const AppFailure('Daily AI limit reached', code: 'rate_limited');
      }
      if (e.status == 401) {
        throw const AppFailure(
          'Please sign in again to use AI features.',
          code: 'unauthorized',
        );
      }
      throw const AppFailure(
        'Could not reach the AI service right now. Please try again.',
        code: 'function_error',
        isRetryable: true,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
