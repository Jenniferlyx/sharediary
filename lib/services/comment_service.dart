import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/comment.dart';
import 'binding_service.dart';

class CommentService {
  static final CommentService _instance = CommentService._internal();
  factory CommentService() => _instance;
  CommentService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BindingService _bindingService = BindingService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  static const String _personalDiaryEntriesCollectionName =
      'personal_diary_entries';
  static const String _sharedDiaryEntriesCollectionName =
      'shared_diary_entries';
  static const String _commentsCollectionName = 'comments';

  /// Helper: comments collection ref under a specific entry
  CollectionReference<Map<String, dynamic>> _personalCommentsCol(
    String diaryEntryId,
  ) {
    return _firestore
        .collection(_personalDiaryEntriesCollectionName)
        .doc(diaryEntryId)
        .collection(_commentsCollectionName);
  }

  CollectionReference<Map<String, dynamic>> _sharedCommentsCol(
    String diaryEntryId,
  ) {
    return _firestore
        .collection(_sharedDiaryEntriesCollectionName)
        .doc(diaryEntryId)
        .collection(_commentsCollectionName);
  }

  // 获取当前用户的显示名称
  Future<String> _getCurrentUserDisplayName() async {
    final user = _auth.currentUser;
    if (user == null) return 'User';

    // 首先尝试从 Firestore 获取显示名称
    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        final userData = userDoc.data()!;
        return userData['displayName'] ??
            user.displayName ??
            user.email?.split('@').first ??
            'Unknown';
      }
    } catch (e) {
      print('Error getting user display name from Firestore: $e');
    }

    // 降级到 Firebase Auth 的显示名称
    return user.displayName ?? user.email?.split('@').first ?? 'User';
  }

  // 添加评论
  Future<void> addComment({
    required final String diaryEntryId,
    required final String authorId,
    required final String content,
  }) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      // 获取当前用户的显示名称
      final authorDisplayName = await _getCurrentUserDisplayName();

      // Check if user has an active binding
      final binding = await _bindingService.getActiveBinding(currentUserId);
      DocumentReference ref;
      if (binding != null && binding.isActive && binding.userId2 != null) {
        ref = _sharedCommentsCol(diaryEntryId).doc();
      } else {
        ref = _personalCommentsCol(diaryEntryId).doc();
      }

      await ref.set({
        'id': ref.id,
        'content': content.trim(),
        'date': DateTime.now(),
        'authorId': authorId,
        'authorDisplayName': authorDisplayName,
        'entryId': diaryEntryId, // 添加 entryId 字段用于 collectionGroup 查询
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

      // Get personal comments
      final personalQs = await _personalCommentsCol(diaryEntryId)
          .orderBy('date', descending: false)
          .get();

      allComments.addAll(personalQs.docs.map((final doc) {
        return Comment.fromFirestoreMap(doc.data());
      }));

      // Check if user has an active binding
      final binding = await _bindingService.getActiveBinding(currentUserId);
      if (binding != null && binding.isActive && binding.userId2 != null) {
        // Get shared comments
        final sharedQs = await _sharedCommentsCol(diaryEntryId)
            .orderBy('date', descending: false)
            .get();

        allComments.addAll(sharedQs.docs.map((final doc) {
          return Comment.fromFirestoreMap(doc.data());
        }));
      }

      // Sort all comments by date (oldest first)
      allComments.sort((a, b) => a.date.compareTo(b.date));

      return allComments;
    } catch (e) {
      return [];
    }
  }

  // 实时监听最新评论（个人 + 共享），默认取最新 N 条
  Stream<List<Comment>> watchRecentCommentsForEntry({
    required String diaryEntryId,
    int limit = 2,
  }) {
    // 个人库：diary_entries/{entryId}/comments
    final personal = _personalCommentsCol(diaryEntryId)
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((qs) =>
            qs.docs.map((d) => Comment.fromFirestoreMap(d.data())).toList());

    // 共享库：shared_diary_entries/{entryId}/comments
    final shared = _sharedCommentsCol(diaryEntryId)
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((qs) =>
            qs.docs.map((d) => Comment.fromFirestoreMap(d.data())).toList());

    // 合并两个流：任何一侧变化都重新出结果（取总的最新 limit 条）
    final controller = StreamController<List<Comment>>();
    List<Comment> latestPersonal = const [];
    List<Comment> latestShared = const [];
    StreamSubscription? sub1, sub2;

    void emit() {
      final merged = <Comment>[...latestPersonal, ...latestShared]
        ..sort((a, b) => b.date.compareTo(a.date));
      controller.add(merged.take(limit).toList());
    }

    sub1 = personal.listen((list) {
      latestPersonal = list;
      emit();
    }, onError: controller.addError);
    sub2 = shared.listen((list) {
      latestShared = list;
      emit();
    }, onError: controller.addError);

    controller.onCancel = () async {
      await sub1?.cancel();
      await sub2?.cancel();
    };

    return controller.stream;
  }

  // 删除评论
  Future<void> deleteComment(
      final String diaryEntryId, final String commentId) async {
    try {
      final snapPersonal = await _firestore
          .collectionGroup(_commentsCollectionName)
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
