import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class WellnessService {
  WellnessService._();

  static final WellnessService instance = WellnessService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('You must be logged in to save wellness records.');
    }

    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _moods =>
      _firestore.collection('users').doc(_userId).collection('moods');

  CollectionReference<Map<String, dynamic>> get _journal =>
      _firestore.collection('users').doc(_userId).collection('journal_entries');

  Future<void> saveMood({
    required String mood,
    required int intensity,
    String note = '',
  }) async {
    await _moods.add({
      'mood': mood,
      'intensity': intensity,
      'note': note.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> moodHistory() {
    return _moods.orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> saveJournalEntry({
    required String title,
    required String content,
  }) async {
    await _journal.add({
      'title': title.trim(),
      'content': content.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> journalEntries() {
    return _journal.orderBy('updatedAt', descending: true).snapshots();
  }

  Future<void> updateJournalEntry({
    required String entryId,
    required String title,
    required String content,
  }) async {
    await _journal.doc(entryId).update({
      'title': title.trim(),
      'content': content.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteJournalEntry(String entryId) async {
    await _journal.doc(entryId).delete();
  }
}
