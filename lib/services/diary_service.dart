import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/diary_entry.dart';

class DiaryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _personalDiaryEntriesCollection =
      'personal_diary_entries';
  static const String _sharedDiaryEntriesCollection = 'shared_diary_entries';
  static const String _usersCollection = 'users';

  // Singleton pattern
  static final DiaryService _instance = DiaryService._internal();
  factory DiaryService() => _instance;
  DiaryService._internal();

  // 获取当前用户的显示名称
  Future<String> getCurrentUserDisplayName() async {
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
            'User';
      }
    } catch (e) {
      print('Error getting user display name from Firestore: $e');
    }

    // 降级到 Firebase Auth 的显示名称
    return user.displayName ?? user.email?.split('@').first ?? 'User';
  }

  // Add a new diary entry
  Future<void> addEntry(final DiaryEntry entry) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      if (entry.isShared) {
        // Store in shared collection
        await _firestore
            .collection(_sharedDiaryEntriesCollection)
            .doc(entry.id)
            .set(entry.toFirestoreMap());
      } else {
        // Store in user's personal collection
        await _firestore
            .collection(_usersCollection)
            .doc(currentUserId)
            .collection(_personalDiaryEntriesCollection)
            .doc(entry.id)
            .set(entry.toFirestoreMap());
      }
    } on FirebaseAuthException catch (e) {
      throw Exception('Failed to add diary entry: $e');
    }
  }

  // Update an existing diary entry
  Future<void> updateEntry(final DiaryEntry updatedEntry) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      DocumentReference docRef;
      if (updatedEntry.isShared) {
        // Update in shared collection
        docRef = _firestore
            .collection(_sharedDiaryEntriesCollection)
            .doc(updatedEntry.id);
      } else {
        // Update in user's personal collection
        docRef = _firestore
            .collection(_usersCollection)
            .doc(currentUserId)
            .collection(_personalDiaryEntriesCollection)
            .doc(updatedEntry.id);
      }

      final docSnapshot = await docRef.get();
      if (!docSnapshot.exists) {
        throw FirebaseException(
            plugin: 'Firestore', message: 'Document does not exist');
      }

      await docRef.update(updatedEntry.toFirestoreMap());
    } on FirebaseException catch (e) {
      throw Exception('Failed to update diary entry: $e');
    }
  }

  // Delete a diary entry
  Future<void> deleteEntry(final DiaryEntry entry) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      DocumentReference docRef;
      if (entry.isShared) {
        // Delete from shared collection
        docRef =
            _firestore.collection(_sharedDiaryEntriesCollection).doc(entry.id);
      } else {
        // Delete from user's personal collection
        docRef = _firestore
            .collection(_usersCollection)
            .doc(currentUserId)
            .collection(_personalDiaryEntriesCollection)
            .doc(entry.id);
      }

      final docSnapshot = await docRef.get();
      if (!docSnapshot.exists) {
        throw FirebaseException(
            plugin: 'Firestore', message: 'Document does not exist');
      }

      await docRef.delete();
    } on FirebaseException catch (e) {
      throw Exception('Failed to delete diary entry: $e');
    }
  }

  // Get all entries sorted by date (newest first)
  Future<List<DiaryEntry>> getAllEntriesSorted() async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        return [];
      }

      List<DiaryEntry> allEntries = [];

      // Get personal entries
      final personalQuerySnapshot = await _firestore
          .collection(_usersCollection)
          .doc(currentUserId)
          .collection(_personalDiaryEntriesCollection)
          .orderBy('date', descending: true)
          .get();

      allEntries.addAll(personalQuerySnapshot.docs
          .map((final doc) => DiaryEntry.fromFirestoreMap(doc.data())));

      // Get shared entries
      final sharedQuerySnapshot = await _firestore
          .collection(_sharedDiaryEntriesCollection)
          .orderBy('date', descending: true)
          .get();

      allEntries.addAll(sharedQuerySnapshot.docs
          .map((final doc) => DiaryEntry.fromFirestoreMap(doc.data())));

      // Sort all entries by date (newest first)
      allEntries.sort((a, b) => b.date.compareTo(a.date));

      return allEntries;
    } catch (e) {
      return [];
    }
  }

  // Watch entries in real-time
  Stream<List<DiaryEntry>> watchUserEntries() {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) {
      return Stream.value(const <DiaryEntry>[]);
    }
    List<DiaryEntry> latestPersonal = const [];
    List<DiaryEntry> latestShared = const [];
    final controller = StreamController<List<DiaryEntry>>();
    void emit() {
      final merged = <DiaryEntry>[...latestPersonal, ...latestShared]
        ..sort((a, b) => b.date.compareTo(a.date));
      controller.add(merged);
    }

    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? personalSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sharedSub;

    // 1) 订阅个人 entries
    personalSub = _firestore
        .collection(_usersCollection)
        .doc(currentUserId)
        .collection(_personalDiaryEntriesCollection)
        .orderBy('date', descending: true)
        .snapshots()
        .listen((qs) {
      latestPersonal =
          qs.docs.map((d) => DiaryEntry.fromFirestoreMap(d.data())).toList();
      emit();
    }, onError: controller.addError);

    // 2) 订阅共享 entries
    sharedSub = _firestore
        .collection(_sharedDiaryEntriesCollection)
        .orderBy('date', descending: true)
        .snapshots()
        .listen((qs) {
      latestShared =
          qs.docs.map((d) => DiaryEntry.fromFirestoreMap(d.data())).toList();
      emit();
    }, onError: controller.addError);

    controller.onCancel = () async {
      await personalSub?.cancel();
      await sharedSub?.cancel();
    };

    return controller.stream;
  }
}
