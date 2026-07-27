import 'package:meta/meta.dart';

@immutable
class HistoryRecord {
  final String id;
  final String contentId;
  final DateTime presentedAt;
  final String? contextType; // e.g., 'Sunday Morning', 'Youth Service', 'Communion'

  const HistoryRecord({
    required this.id,
    required this.contentId,
    required this.presentedAt,
    this.contextType,
  });

  HistoryRecord copyWith({
    String? id,
    String? contentId,
    DateTime? presentedAt,
    String? contextType,
  }) {
    return HistoryRecord(
      id: id ?? this.id,
      contentId: contentId ?? this.contentId,
      presentedAt: presentedAt ?? this.presentedAt,
      contextType: contextType ?? this.contextType,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'content_id': contentId,
      'presented_at': presentedAt.toIso8601String(),
      'context_type': contextType,
    };
  }

  factory HistoryRecord.fromMap(Map<String, dynamic> map) {
    return HistoryRecord(
      id: map['id'] as String,
      contentId: map['content_id'] as String,
      presentedAt: DateTime.parse(map['presented_at'] as String),
      contextType: map['context_type'] as String?,
    );
  }
}