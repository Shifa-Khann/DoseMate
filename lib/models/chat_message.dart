import 'package:flutter/foundation.dart';

/// Source citation returned by the AI medicine assistant.
@immutable
class ChatSource {
  const ChatSource({required this.title, required this.url});

  final String title;
  final String url;

  factory ChatSource.fromJson(Map<String, dynamic> json) {
    return ChatSource(
      title: (json['title'] as String?) ?? 'Source',
      url: (json['url'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'title': title, 'url': url};
}

/// Immutable chat exchange matching `public.ai_conversations`.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.userId,
    required this.message,
    required this.response,
    this.sources = const [],
    this.createdAt,
    this.isEmergency = false,
  });

  final String id;
  final String userId;
  final String message;
  final String response;
  final List<ChatSource> sources;
  final DateTime? createdAt;
  final bool isEmergency;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'];
    final sources = <ChatSource>[];
    if (rawSources is List) {
      for (final item in rawSources) {
        if (item is Map) {
          sources.add(ChatSource.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return ChatMessage(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      response: (json['response'] as String?) ?? '',
      sources: List.unmodifiable(sources),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'] as String)?.toLocal(),
      isEmergency: (json['is_emergency'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'message': message,
      'response': response,
      'sources': sources.map((s) => s.toJson()).toList(),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
    };
  }

  ChatMessage copyWith({
    String? id,
    String? userId,
    String? message,
    String? response,
    List<ChatSource>? sources,
    DateTime? createdAt,
    bool? isEmergency,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      message: message ?? this.message,
      response: response ?? this.response,
      sources: sources ?? this.sources,
      createdAt: createdAt ?? this.createdAt,
      isEmergency: isEmergency ?? this.isEmergency,
    );
  }
}
