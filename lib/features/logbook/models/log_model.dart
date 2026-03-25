import 'package:hive/hive.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;
import 'package:intl/intl.dart';

part 'log_model.g.dart';

@HiveType(typeId: 0)
class LogModel {
  @HiveField(0)
  final String? id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String description;

  @HiveField(3)
  final String date;

  @HiveField(4)
  final String authorId;

  @HiveField(5)
  final String teamId;

  @HiveField(6)
  final String category;
  
  @HiveField(7)
  final bool isPublic;

  LogModel({
    this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.authorId,
    required this.teamId,
    this.category = 'Software',
    this.isPublic = true, // Public by default
  });

  // ── Timestamp helpers ─────────────────────────────────────────────────────
  String get relativeTime {
    try {
      final DateTime logDate = DateTime.parse(date);
      final Duration diff = DateTime.now().difference(logDate);

      if (diff.inSeconds < 60) {
        return 'Baru saja';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes} menit yang lalu';
      } else if (diff.inHours < 24) {
        return '${diff.inHours} jam yang lalu';
      } else if (diff.inDays < 7) {
        return '${diff.inDays} hari yang lalu';
      } else {
        return DateFormat('d MMM yyyy', 'id').format(logDate);
      }
    } catch (_) {
      return date;
    }
  }

  String get formattedDate {
    try {
      final DateTime logDate = DateTime.parse(date);
      return DateFormat("EEEE, d MMMM yyyy '•' HH:mm", 'id').format(logDate);
    } catch (_) {
      return date;
    }
  }

  LogModel copyWith({
    String? id,
    String? title,
    String? description,
    String? date,
    String? authorId,
    String? teamId,
    String? category,
    bool? isPublic,
  }) {
    return LogModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      date: date ?? this.date,
      authorId: authorId ?? this.authorId,
      teamId: teamId ?? this.teamId,
      category: category ?? this.category,
      isPublic: isPublic ?? this.isPublic,
    );
  }

  Map<String, dynamic> toMap() {
    // FIX: Only convert id to ObjectId if it is a valid 24-char hex string.
    // pending_ ids and null ids must NOT be passed to ObjectId.fromHexString —
    // that throws "Expected hexadecimal string with length of 24".
    // Omitting _id entirely lets Atlas generate a proper ObjectId on insert.
    final bool hasValidId = id != null &&
        id!.isNotEmpty &&
        !id!.startsWith('pending_') &&
        id!.length == 24;

    return {
      if (hasValidId) '_id': ObjectId.fromHexString(id!),
      // If id is null or pending_, _id is omitted → Atlas assigns ObjectId
      'title': title,
      'description': description,
      'date': date,
      'authorId': authorId,
      'teamId': teamId,
      'category': category,
      'isPublic': isPublic,
    };
  }

  factory LogModel.fromMap(Map<String, dynamic> map) {
    return LogModel(
      id: (map['_id'] is ObjectId)
          ? (map['_id'] as ObjectId).oid
          : map['_id']?.toString(),
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      date: (map['date'] as String?) ?? '',
      authorId: (map['authorId'] as String?) ?? 'unknown_user',
      teamId: (map['teamId'] as String?) ?? 'no_team',
      category: (map['category'] as String?) ?? 'Software',
      isPublic: (map['isPublic'] as bool?) ?? true,
    );
  }
}