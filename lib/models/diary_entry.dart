import 'package:cloud_firestore/cloud_firestore.dart';

class DiaryEntry {
  final String id;
  final DateTime date;
  final String? title;
  final String content;
  final String mood;
  final String authorId;
  final String authorDisplayName;
  final bool isShared;
  final String? bindingId;
  final List<String> imageUrls;

  DiaryEntry({
    required this.id,
    required this.date,
    this.title,
    required this.content,
    required this.mood,
    required this.authorId,
    required this.authorDisplayName,
    this.isShared = false,
    this.bindingId,
    this.imageUrls = const [],
  });

  // Firestore specific methods
  Map<String, dynamic> toFirestoreMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'mood': mood,
      'date': Timestamp.fromDate(date),
      'authorId': authorId,
      'authorDisplayName': authorDisplayName,
      'isShared': isShared,
      'bindingId': bindingId,
      'imageUrls': imageUrls,
    };
  }

  factory DiaryEntry.fromFirestoreMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'],
      title: map['title'],
      content: map['content'],
      mood: map['mood'],
      date: (map['date'] as Timestamp).toDate(),
      authorId: map['authorId'] ?? '',
      authorDisplayName: map['authorDisplayName'] as String? ?? 'User',
      isShared: map['isShared'] ?? false,
      bindingId: map['bindingId'],
      imageUrls: (map['imageUrls'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }

  DiaryEntry copyWith({
    String? id,
    DateTime? date,
    String? title,
    String? content,
    String? mood,
    String? authorId,
    String? authorDisplayName,
    bool? isShared,
    String? bindingId,
    List<String>? imageUrls,
  }) {
    return DiaryEntry(
      id: id ?? this.id,
      date: date ?? this.date,
      title: title ?? this.title,
      content: content ?? this.content,
      mood: mood ?? this.mood,
      authorId: authorId ?? this.authorId,
      authorDisplayName: authorDisplayName ?? this.authorDisplayName,
      isShared: isShared ?? this.isShared,
      bindingId: bindingId ?? this.bindingId,
      imageUrls: imageUrls ?? this.imageUrls,
    );
  }
}
