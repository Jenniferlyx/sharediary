import 'package:cloud_firestore/cloud_firestore.dart';

class Comment {
  final String id;
  final String authorId;
  final String content;
  final DateTime date;

  Comment({
    required this.id,
    required this.authorId,
    required this.content,
    required this.date,
  });

  // Firestore specific methods
  Map<String, dynamic> toFirestoreMap() {
    return {
      'id': id,
      'authorId': authorId,
      'content': content,
      'date': Timestamp.fromDate(date),
    };
  }

  factory Comment.fromFirestoreMap(Map<String, dynamic> map) {
    return Comment(
      id: map['id'] as String,
      authorId: map['authorId'] as String,
      content: map['content'] as String,
      date: (map['date'] as Timestamp).toDate(),
    );
  }

}
