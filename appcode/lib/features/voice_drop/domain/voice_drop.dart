class VoiceDrop {
  const VoiceDrop({
    required this.id,
    required this.senderId,
    required this.storagePath,
    required this.durationMs,
    required this.expiresAt,
    this.starred = false,
    this.canStar = false,
  });

  final String id;
  final String senderId;
  final String storagePath;
  final int durationMs;
  final DateTime expiresAt;

  /// Kept for good, whatever [expiresAt] says.
  final bool starred;

  /// False when this database cannot keep stars yet.
  final bool canStar;

  bool get expired => !expiresAt.isAfter(DateTime.now());

  /// Still here only because of its star, so it is nothing new.
  bool get onlyStarred => starred && expired;

  /// Voice notes always last a day.
  DateTime get sentAt => expiresAt.subtract(const Duration(hours: 24));

  factory VoiceDrop.fromMap(Map<String, dynamic> map) {
    return VoiceDrop(
      id: map['id'] as String,
      senderId: map['sender_id'] as String,
      storagePath: map['storage_path'] as String,
      durationMs: map['duration_ms'] as int,
      expiresAt: DateTime.parse(map['expires_at'] as String),
      starred: map['kept_at'] != null,
      canStar: map.containsKey('kept_at'),
    );
  }
}