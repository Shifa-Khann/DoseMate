import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../models/chat_message.dart';
import '../repositories/chat_repository.dart';
import '../services/ai_service.dart';

/// Manages AI assistant conversation history and immediate emergency safety.
class ChatProvider extends ChangeNotifier {
  ChatProvider(this._chatRepo, this._aiService);

  static const String emergencyBannerMessage =
      'Contact emergency services now (for example 911 / 112 / 999 or your '
      'local emergency number) or go to the nearest emergency department '
      'immediately.';

  static final List<RegExp> _emergencyPatterns = [
    RegExp(r'\boverdose\b', caseSensitive: false),
    RegExp(r'\btrouble\s+breathing\b', caseSensitive: false),
    RegExp(r'\bdifficulty\s+breathing\b', caseSensitive: false),
    RegExp(r"\bcan'?t\s+breathe\b", caseSensitive: false),
    RegExp(r'\bchest\s+pain\b', caseSensitive: false),
    RegExp(r'\bsevere\s+allergic\b', caseSensitive: false),
    RegExp(r'\banaphylaxis\b', caseSensitive: false),
    RegExp(r'\bself[- ]?harm\b', caseSensitive: false),
    RegExp(r'\bsuicid(?:e|al)\b', caseSensitive: false),
  ];

  final ChatRepository _chatRepo;
  final AiService _aiService;

  List<ChatMessage> _messages = const [];
  bool _isLoading = false;
  bool _isSending = false;
  AppFailure? _error;

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  AppFailure? get error => _error;

  static bool isEmergencyText(String text) =>
      _emergencyPatterns.any((re) => re.hasMatch(text));

  Future<void> loadHistory() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _messages = List.unmodifiable(await _chatRepo.fetchHistory());
    } on AppFailure catch (failure) {
      _error = failure;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendMessage({
    required String message,
    String? medicineName,
    String? genericName,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return false;

    _error = null;

    // Show emergency guidance immediately without waiting for any network call.
    if (isEmergencyText(trimmed)) {
      _messages = List.unmodifiable([
        ..._messages,
        ChatMessage(
          id: 'local-emergency-${DateTime.now().millisecondsSinceEpoch}',
          userId: '',
          message: trimmed,
          response: emergencyBannerMessage,
          createdAt: DateTime.now(),
          isEmergency: true,
        ),
      ]);
      notifyListeners();
      return true;
    }

    _isSending = true;
    notifyListeners();
    try {
      final reply = await _aiService.askAssistant(
        message: trimmed,
        medicineName: medicineName,
        genericName: genericName,
      );
      _messages = List.unmodifiable([
        ..._messages,
        ChatMessage(
          id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
          userId: '',
          message: trimmed,
          response: reply.response,
          sources: reply.sources,
          createdAt: DateTime.now(),
          isEmergency: reply.isEmergency,
        ),
      ]);
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  void clear() {
    _messages = const [];
    _isLoading = false;
    _isSending = false;
    _error = null;
    notifyListeners();
  }
}
