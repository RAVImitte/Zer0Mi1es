/// Same window as an unanswered talk ping — a thought for the waking day.
const kLoveNoteTtl = Duration(hours: 8);

const kLoveNoteMaxChars = 120;

/// Something the partner sent while this phone was not looking.
class AwayDrop {
  const AwayDrop({
    required this.type,
    required this.createdAt,
    this.message,
    this.emoji,
    this.count = 1,
  });

  final String type;
  final String? message;
  final String? emoji;
  final DateTime createdAt;

  /// Repeats of the same gesture share one card.
  final int count;
}

/// Three kisses in a row become one card that says so.
List<AwayDrop> groupDrops(List<AwayDrop> drops) {
  final grouped = <AwayDrop>[];
  for (final drop in drops) {
    final last = grouped.isEmpty ? null : grouped.last;
    final plain = drop.message == null || drop.message!.isEmpty;
    if (last != null &&
        plain &&
        last.type == drop.type &&
        (last.message == null || last.message!.isEmpty)) {
      grouped[grouped.length - 1] = AwayDrop(
        type: drop.type,
        createdAt: drop.createdAt,
        count: last.count + 1,
      );
    } else {
      grouped.add(drop);
    }
  }
  return grouped;
}

class LoveDropMessage {
  const LoveDropMessage(
    this.type,
    this.message, {
    this.emoji,
    this.senderId,
    this.createdAt,
  });

  final String type;
  final String? message;
  final String? emoji;
  final String? senderId;

  /// By the server's clock.
  final DateTime? createdAt;
}

/// A note kept in the box.
class KeptNote {
  const KeptNote({
    required this.text,
    required this.mine,
    required this.createdAt,
    this.emoji,
  });

  final String text;
  final bool mine;
  final String? emoji;
  final DateTime createdAt;
}

class LatestLoveNote {
  const LatestLoveNote({
    required this.senderId,
    required this.message,
    required this.createdAt,
    this.emoji,
  });

  final String senderId;
  final String message;
  final DateTime createdAt;
  final String? emoji;

  bool get isExpired => DateTime.now().isAfter(createdAt.add(kLoveNoteTtl));
}
