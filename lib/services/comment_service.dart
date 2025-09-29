import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:diary_app/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/comment.dart';

class CommentService {
  static final CommentService _instance = CommentService._internal();
  factory CommentService() => _instance;
  CommentService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AuthService _authService = AuthService();
  static const String _commentsCollection = 'comments';

  // 添加评论
  Future<void> addComment({
    required final String diaryEntryId,
    required final String authorId,
    required final String content,
    required final bool isShared,
  }) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      final authorDisplayName = await _authService.getCurrentUserDisplayName();
      DocumentReference ref = _firestore.collection(_commentsCollection).doc();

      await ref.set({
        'id': ref.id,
        'content': content.trim(),
        'date': DateTime.now(),
        'authorId': authorId,
        'authorDisplayName': authorDisplayName,
        'entryId': diaryEntryId,
      });
    } catch (e) {
      throw Exception('Failed to add comment: $e');
    }
  }

  // 获取日记的所有评论
  Future<List<Comment>> getCommentsForEntry(final String diaryEntryId) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        return [];
      }

      List<Comment> allComments = [];
      final qs = await _firestore
          .collection(_commentsCollection)
          .where('entryId', isEqualTo: diaryEntryId)
          // .orderBy('date', descending: false)
          .get();

      allComments.addAll(qs.docs.map((final doc) {
        return Comment.fromFirestoreMap(doc.data());
      }));
      allComments.sort((a, b) => a.date.compareTo(b.date));

      return allComments;
    } catch (e) {
      return [];
    }
  }

  // 实时监听最新评论，默认取最新 N 条
  Stream<List<Comment>> watchRecentCommentsForEntry({
    required String diaryEntryId,
    int limit = 2,
  }) {
    final comments = _firestore
        .collection(_commentsCollection)
        .where('entryId', isEqualTo: diaryEntryId)
        // .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((qs) =>
            qs.docs.map((d) => Comment.fromFirestoreMap(d.data())).toList());

    final controller = StreamController<List<Comment>>();
    StreamSubscription? sub;

    sub = comments.listen((list) {
      controller.add(list);
    }, onError: controller.addError);

    controller.onCancel = () async {
      await sub?.cancel();
    };

    return controller.stream;
  }

  // 删除评论
  Future<void> deleteComment(
      final String diaryEntryId, final String commentId) async {
    try {
      final snapPersonal = await _firestore
          .collection(_commentsCollection)
          .where('entryId', isEqualTo: diaryEntryId)
          .where('id', isEqualTo: commentId)
          .limit(1)
          .get();

      if (snapPersonal.docs.isEmpty) {
        throw Exception('Comment not found');
      }
      await snapPersonal.docs.first.reference.delete();
    } catch (e) {
      throw Exception('Failed to delete comment: $e');
    }
  }
}
