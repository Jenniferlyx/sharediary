import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:diary_app/services/binding_service.dart';
import 'package:diary_app/services/image_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/diary_entry.dart';

class DiaryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final BindingService _bindingService = BindingService();
  final ImageService _imageService = ImageService();
  static const String _personalDiaryEntriesCollection =
      'personal_diary_entries';
  static const String _sharedDiaryEntriesCollection = 'shared_diary_entries';
  static const String _usersCollection = 'users';
  static const String _bindingCollection = 'bindings';

  // Singleton pattern
  static final DiaryService _instance = DiaryService._internal();
  factory DiaryService() => _instance;
  DiaryService._internal();

  DocumentReference<Map<String, dynamic>> _personalEntryDoc(
      String uid, String entryId) {
    return _firestore
        .collection(_usersCollection)
        .doc(uid)
        .collection(_personalDiaryEntriesCollection)
        .doc(entryId);
  }

  DocumentReference<Map<String, dynamic>> _sharedEntryDoc(
      String bindingId, String entryId) {
    return _firestore
        .collection(_bindingCollection)
        .doc(bindingId)
        .collection(_sharedDiaryEntriesCollection)
        .doc(entryId);
  }

  Future<List<String>> _uploadImages(List<File> imageFiles, String entryId,
      {String? bindingId}) async {
    final imageUrls = <String>[];
    for (var imageFile in imageFiles) {
      final imageUrl = await _imageService.uploadImage(imageFile, entryId,
          bindingId: bindingId);
      imageUrls.add(imageUrl!);
    }
    return imageUrls;
  }

  Future<void> _deleteImagesByUrl(List<String> urls) async {
    for (final u in urls) {
      if (u.isNotEmpty) {
        await _imageService.deleteImage(u);
      }
    }
  }

  // Add a new diary entry
  Future<void> addEntry(final DiaryEntry entry, List<File> imageFiles) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      if (entry.isShared) {
        // For shared entries, we need to get the user's active binding ID
        final binding = await _bindingService.getActiveBinding(currentUserId);
        if (binding == null) {
          throw Exception(
              'No active binding found. Cannot create shared entry.');
        }
        final bindingId = binding.id;
        final imageUrls =
            await _uploadImages(imageFiles, entry.id, bindingId: bindingId);
        final finalEntry =
            entry.copyWith(bindingId: bindingId, imageUrls: imageUrls);
        await _sharedEntryDoc(bindingId, entry.id)
            .set(finalEntry.toFirestoreMap());
      } else {
        final imageUrls = await _uploadImages(imageFiles, entry.id);
        final finalEntry = entry.copyWith(imageUrls: imageUrls);
        await _personalEntryDoc(currentUserId, entry.id)
            .set(finalEntry.toFirestoreMap());
      }
    } on FirebaseAuthException catch (e) {
      throw Exception('Failed to add diary entry: $e');
    }
  }

  // Update an existing diary entry
  Future<void> updateEntry(
    final DiaryEntry updatedEntry,
    List<File> imagesToAdd,
    List<String>? keepImageUrls, // if null, keep all existing images
  ) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        throw Exception('User not authenticated');
      }

      DocumentReference docRef;

      if (updatedEntry.isShared) {
        // For shared entries, ensure bindingId is set
        if (updatedEntry.bindingId == null) {
          throw Exception(
              'No active binding found. Cannot update shared entry.');
        }
        docRef = _sharedEntryDoc(updatedEntry.bindingId!, updatedEntry.id);
      } else {
        // Update in user's personal collection
        docRef = _personalEntryDoc(currentUserId, updatedEntry.id);
      }

      final docSnapshot = await docRef.get();
      if (!docSnapshot.exists) {
        throw FirebaseException(
            plugin: 'Firestore', message: 'Document does not exist');
      }

      // Get the existing entry to check for old image
      final existingEntry = DiaryEntry.fromFirestoreMap(
          docSnapshot.data() as Map<String, dynamic>);
      final existingImageUrls = existingEntry.imageUrls;
      keepImageUrls = keepImageUrls ?? existingImageUrls;

      // (1) delete images that user removed
      final toDelete = existingImageUrls
          .where((url) => !keepImageUrls!.contains(url))
          .toList();
      if (toDelete.isNotEmpty) {
        await _deleteImagesByUrl(toDelete);
      }

      // (2) upload new images
      final newImageUrls = await _uploadImages(imagesToAdd, updatedEntry.id,
          bindingId: updatedEntry.bindingId);

      // (3) merge all image urls
      final finalImageUrls = [...keepImageUrls, ...newImageUrls];
      final finalEntry = updatedEntry.copyWith(imageUrls: finalImageUrls);
      await docRef.update(finalEntry.toFirestoreMap());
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
        docRef = _sharedEntryDoc(entry.bindingId!, entry.id);
      } else {
        docRef = _personalEntryDoc(currentUserId, entry.id);
      }

      final docSnapshot = await docRef.get();
      if (!docSnapshot.exists) {
        throw FirebaseException(
            plugin: 'Firestore', message: 'Document does not exist');
      }

      final existingEntry = DiaryEntry.fromFirestoreMap(
          docSnapshot.data() as Map<String, dynamic>);
      if (existingEntry.imageUrls.isNotEmpty) {
        await _deleteImagesByUrl(existingEntry.imageUrls);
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

      // Get shared entries for user's active binding
      final binding = await _bindingService.getActiveBinding(currentUserId);
      final bindingId = binding?.id;
      if (bindingId != null) {
        final sharedQuerySnapshot = await _firestore
            .collection(_bindingCollection)
            .doc(bindingId)
            .collection(_sharedDiaryEntriesCollection)
            .orderBy('date', descending: true)
            .get();

        allEntries.addAll(sharedQuerySnapshot.docs
            .map((final doc) => DiaryEntry.fromFirestoreMap(doc.data())));
      }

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

    // 2) 订阅共享 entries (按 bindingId 过滤)
    _bindingService.getActiveBinding(currentUserId).then((binding) {
      final bindingId = binding?.id;
      if (bindingId != null) {
        sharedSub = _firestore
            .collection(_bindingCollection)
            .doc(bindingId)
            .collection(_sharedDiaryEntriesCollection)
            .orderBy('date', descending: true)
            .snapshots()
            .listen((qs) {
          latestShared = qs.docs
              .map((d) => DiaryEntry.fromFirestoreMap(d.data()))
              .toList();
          emit();
        }, onError: controller.addError);
      }
    });

    controller.onCancel = () async {
      await personalSub?.cancel();
      await sharedSub?.cancel();
    };

    return controller.stream;
  }
}
