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

  CollectionReference<Map<String, dynamic>> get _trustedContacts => _firestore
      .collection('users')
      .doc(_userId)
      .collection('trusted_contacts');

  // MOOD RECORDS

  /// [extra] holds optional experience-pattern fields from the check-in
  /// cards (see PatternService): pattern, patternMix, patternConfidence,
  /// patternHeaviness, patternModelVersion, cards, safetyFlag.
  Future<void> saveMood({
    required String mood,
    required int intensity,
    String note = '',
    Map<String, dynamic> extra = const {},
  }) async {
    await _moods.add({
      'mood': mood,
      'intensity': intensity,
      'note': note.trim(),
      ...extra,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> moodHistory() {
    return _moods.orderBy('createdAt', descending: true).snapshots();
  }

  /// Latest mood records as plain maps, newest first.
  Future<List<Map<String, dynamic>>> recentMoods({int limit = 20}) async {
    final result = await _moods
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return [for (final d in result.docs) d.data()];
  }

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> latestMood() async {
    final result =
        await _moods.orderBy('createdAt', descending: true).limit(1).get();

    if (result.docs.isEmpty) return null;

    return result.docs.first;
  }

  // JOURNAL ENTRIES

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

  // TRUSTED CONTACTS

  // Philippine mobile number format: 09XXXXXXXXX
  bool _isValidPhilippineNumber(String phone) {
    return RegExp(r'^09\d{9}$').hasMatch(phone.trim());
  }

  Future<void> addTrustedContact({
    required String name,
    required String phone,
    String relationship = '',
  }) async {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();

    if (cleanName.isEmpty) {
      throw ArgumentError('Name is required.');
    }

    if (cleanPhone.isEmpty) {
      throw ArgumentError('Phone number is required.');
    }

    if (!_isValidPhilippineNumber(cleanPhone)) {
      throw ArgumentError(
        'Phone number must be 11 digits and start with 09.',
      );
    }

    await _trustedContacts.add({
      'name': cleanName,
      'phone': cleanPhone,
      'relationship': relationship.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> trustedContacts() {
    return _trustedContacts.orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> updateTrustedContact({
    required String contactId,
    required String name,
    required String phone,
    String relationship = '',
  }) async {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();

    if (cleanName.isEmpty) {
      throw ArgumentError('Name is required.');
    }

    if (cleanPhone.isEmpty) {
      throw ArgumentError('Phone number is required.');
    }

    if (!_isValidPhilippineNumber(cleanPhone)) {
      throw ArgumentError(
        'Phone number must be 11 digits and start with 09.',
      );
    }

    await _trustedContacts.doc(contactId).update({
      'name': cleanName,
      'phone': cleanPhone,
      'relationship': relationship.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteTrustedContact(String contactId) async {
    await _trustedContacts.doc(contactId).delete();
  }
}
