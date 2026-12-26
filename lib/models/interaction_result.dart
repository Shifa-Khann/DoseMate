import 'package:flutter/foundation.dart';

/// One openFDA drug label interaction mention between two medicines.
@immutable
class InteractionMatch {
  const InteractionMatch({
    required this.sourceMedicine,
    required this.targetMedicine,
    required this.excerpt,
    required this.sourceUrl,
  });

  final String sourceMedicine;
  final String targetMedicine;
  final String excerpt;
  final String sourceUrl;

  factory InteractionMatch.fromJson(Map<String, dynamic> json) {
    return InteractionMatch(
      sourceMedicine: (json['source_medicine'] as String?) ?? '',
      targetMedicine: (json['target_medicine'] as String?) ?? '',
      excerpt: (json['excerpt'] as String?) ?? '',
      sourceUrl: (json['source_url'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'source_medicine': sourceMedicine,
    'target_medicine': targetMedicine,
    'excerpt': excerpt,
    'source_url': sourceUrl,
  };

  InteractionMatch copyWith({
    String? sourceMedicine,
    String? targetMedicine,
    String? excerpt,
    String? sourceUrl,
  }) {
    return InteractionMatch(
      sourceMedicine: sourceMedicine ?? this.sourceMedicine,
      targetMedicine: targetMedicine ?? this.targetMedicine,
      excerpt: excerpt ?? this.excerpt,
      sourceUrl: sourceUrl ?? this.sourceUrl,
    );
  }
}

/// Result returned by the `check-interactions` Edge Function.
@immutable
class InteractionResult {
  const InteractionResult({
    required this.found,
    required this.message,
    required this.databaseNote,
    required this.matches,
    this.explanation,
  });

  static const String noInfoFoundMessage =
      'No information found. This does not mean the combination is safe. Ask a pharmacist or doctor.';

  static const String defaultDatabaseNote =
      'This check searches official openFDA drug labels only and is not a complete interaction database.';

  final bool found;
  final String message;
  final String databaseNote;
  final List<InteractionMatch> matches;
  final String? explanation;

  factory InteractionResult.fromJson(Object? json) {
    if (json is! Map) {
      return const InteractionResult(
        found: false,
        message: noInfoFoundMessage,
        databaseNote: defaultDatabaseNote,
        matches: [],
      );
    }
    final map = Map<String, dynamic>.from(json);
    final rawMatches = map['matches'];
    final matches = <InteractionMatch>[];
    if (rawMatches is List) {
      for (final item in rawMatches) {
        if (item is Map) {
          matches.add(
            InteractionMatch.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final found = (map['found'] as bool?) ?? matches.isNotEmpty;
    final rawMessage = (map['message'] as String?)?.trim() ?? '';
    final rawNote = (map['database_note'] as String?)?.trim() ?? '';
    final rawExplanation = (map['explanation'] as String?)?.trim();

    return InteractionResult(
      found: found,
      message: found
          ? (rawMessage.isEmpty
                ? 'Potential label mentions found.'
                : rawMessage)
          : noInfoFoundMessage,
      databaseNote: rawNote.isEmpty ? defaultDatabaseNote : rawNote,
      matches: List.unmodifiable(matches),
      explanation: (rawExplanation == null || rawExplanation.isEmpty)
          ? null
          : rawExplanation,
    );
  }

  Map<String, dynamic> toJson() => {
    'found': found,
    'message': message,
    'database_note': databaseNote,
    'matches': matches.map((m) => m.toJson()).toList(),
    'explanation': explanation,
  };

  InteractionResult copyWith({
    bool? found,
    String? message,
    String? databaseNote,
    List<InteractionMatch>? matches,
    String? explanation,
  }) {
    return InteractionResult(
      found: found ?? this.found,
      message: message ?? this.message,
      databaseNote: databaseNote ?? this.databaseNote,
      matches: matches ?? this.matches,
      explanation: explanation ?? this.explanation,
    );
  }
}
