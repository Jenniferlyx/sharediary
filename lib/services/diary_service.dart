import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/diary_entry.dart';
import 'binding_service.dart';

class DiaryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BindingService _bindingService = BindingService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _diaryEntriesCollectionName = 'diary_entries';
  static const String _usersCollectionName = 'users';

  // Singleton pattern
  static final DiaryService _instance = DiaryService._internal();
  factory DiaryService() => _instance;
  DiaryService._internal();

  // Add a new diary entry
  Future<void> addEntry(final DiaryEntry entry) async {
    try {
      await _firestore
          .collection(_usersCollectionName)
          .doc(_auth.currentUser?.uid)
          .collection(_diaryEntriesCollectionName)
          .doc(entry.id)
          .set(entry.toFirestoreMap());
    } on FirebaseAuthException catch (e) {
      throw Exception('Failed to add diary entry: $e');
    }
  }

  // Update an existing diary entry
  Future<void> updateEntry(final DiaryEntry updatedEntry) async {
    final docRef = _firestore
        .collection(_usersCollectionName)
        .doc(_auth.currentUser?.uid)
        .collection(_diaryEntriesCollectionName)
        .doc(updatedEntry.id);
    final docSnapshot = await docRef.get();
    if (!docSnapshot.exists) {
      throw FirebaseException(
          plugin: 'Firestore', message: 'Document does not exist');
    }
    try {
      await docRef.update(updatedEntry.toFirestoreMap());
    } on FirebaseException catch (e) {
      throw Exception('Failed to update diary entry: $e');
    }
  }

  // Delete a diary entry
  Future<void> deleteEntry(final String id) async {
    final docRef = _firestore
        .collection(_usersCollectionName)
        .doc(_auth.currentUser?.uid)
        .collection(_diaryEntriesCollectionName)
        .doc(id);
    final docSnapshot = await docRef.get();
    if (!docSnapshot.exists) {
      throw FirebaseException(
          plugin: 'Firestore', message: 'Document does not exist');
    }
    try {
      await docRef.delete();
    } on FirebaseException catch (e) {
      throw Exception('Failed to delete diary entry: $e');
    }
  }

  // Get all entries sorted by date (newest first)
  Future<List<DiaryEntry>> getAllEntriesSorted() async {
    try {
      final querySnapshot = await _firestore
          .collection(_usersCollectionName)
          .doc(_auth.currentUser?.uid)
          .collection(_diaryEntriesCollectionName)
          .orderBy('date', descending: true)
          .get();

      return querySnapshot.docs
          .map((final doc) => DiaryEntry.fromFirestoreMap(doc.data()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // Watch entries in real-time
  Stream<List<DiaryEntry>> watchUserEntries() {
    return _firestore
        .collection(_usersCollectionName)
        .doc(_auth.currentUser?.uid)
        .collection(_diaryEntriesCollectionName)
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => DiaryEntry.fromFirestoreMap(doc.data()))
            .toList());
  }

  // UI 侧用于查询绑定信息的简易接口
  Future<Map<String, dynamic>?> getBindingInfo(final String userId) async {
    final binding = await _bindingService.getActiveBinding(userId);
    if (binding == null) return null;

    return {
      'bindingId': binding.id,
      'bindingCode': binding.bindingCode,
      'partnerId': binding.getOtherUserId(userId),
      'createdAt': binding.createdAt,
    };
  }
}
