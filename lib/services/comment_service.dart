import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/comment.dart';

class CommentService {
  static final CommentService _instance = CommentService._internal();
  factory CommentService() => _instance;
  CommentService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _diaryEntriesCollectionName = 'diary_entries';
  static const String _commentsCollectionName = 'comments';

  /// Helper: comments collection ref under a specific entry
  CollectionReference<Map<String, dynamic>> _commentsCol(
    String diaryEntryId,
  ) {
    return _firestore
        .collection(_diaryEntriesCollectionName)
        .doc(diaryEntryId)
        .collection(_commentsCollectionName);
  }

  // 添加评论
  Future<void> addComment({
    required final String diaryEntryId,
    required final String authorId,
    required final String content,
  }) async {
    final ref = _commentsCol(diaryEntryId).doc(); // auto id
    await ref.set({
      'id': ref.id,
      'content': content.trim(),
      'date': DateTime.now(),
      'authorId': authorId,
    });
  }

  // 获取日记的所有评论
  Future<List<Comment>> getCommentsForEntry(final String diaryEntryId) async {
    try {
      final qs = await _commentsCol(diaryEntryId)
          .orderBy('date', descending: false)
          .get();

      return qs.docs.map((final doc) {
        return Comment.fromFirestoreMap(doc.data());
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // 删除评论
  Future<void> deleteComment(
      final String diaryEntryId, final String commentId) async {
    await _commentsCol(diaryEntryId).doc(commentId).delete();
  }
}
