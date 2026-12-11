import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  bool _googleInitialized = false;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  bool get isGoogleLinked {
    final user = _auth.currentUser;

    if (user == null) return false;

    return user.providerData.any(
      (provider) => provider.providerId == 'google.com',
    );
  }

  Future<void> _initializeGoogle() async {
    if (_googleInitialized) return;

    await _googleSignIn.initialize();

    _googleInitialized = true;
  }

  Future<AuthCredential> _getGoogleCredential() async {
    await _initializeGoogle();

    final googleUser = await _googleSignIn.authenticate();
    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null) {
      throw Exception(
        'Google authentication failed because no ID token was returned.',
      );
    }

    return GoogleAuthProvider.credential(
      idToken: idToken,
    );
  }

  // CREATE ACCOUNT
  Future<UserCredential> register({
    required String username,
    required String email,
    required String password,
    required String phoneNumber,
  }) async {
    final cleanUsername = username.trim();
    final cleanEmail = email.trim();
    final cleanPhoneNumber = phoneNumber.trim();

    // Validate Philippine mobile number.
    if (!RegExp(r'^09\d{9}$').hasMatch(cleanPhoneNumber)) {
      throw ArgumentError(
        'Contact number must be a valid 11-digit Philippine mobile number.',
      );
    }

    final credential = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Account creation failed.');
    }

    await user.updateDisplayName(cleanUsername);

    await _firestore.collection('users').doc(user.uid).set({
      'username': cleanUsername,
      'email': cleanEmail,
      'phoneNumber': cleanPhoneNumber,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await user.sendEmailVerification();

    return credential;
  }

  // EMAIL AND PASSWORD LOGIN
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // GOOGLE SIGN-IN
  Future<UserCredential> signInWithGoogle() async {
    final credential = await _getGoogleCredential();

    final result = await _auth.signInWithCredential(credential);
    final user = result.user;

    if (user == null) {
      throw Exception('Google sign-in failed.');
    }

    final userDoc = _firestore.collection('users').doc(user.uid);
    final existingDoc = await userDoc.get();

    if (!existingDoc.exists) {
      final username =
          user.displayName ?? user.email?.split('@').first ?? 'Kalma User';

      await userDoc.set({
        'username': username,
        'email': user.email,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    return result;
  }

  // EMAIL VERIFICATION
  Future<bool> reloadVerificationStatus() async {
    final user = _auth.currentUser;

    if (user == null) return false;

    await user.reload();

    return _auth.currentUser?.emailVerified ?? false;
  }

  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No signed-in account.');
    }

    await user.sendEmailVerification();
  }

  // PASSWORD RESET
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // GET USERNAME
  Future<String> getUsername() async {
    final user = _auth.currentUser;

    if (user == null) return '';

    final doc = await _firestore.collection('users').doc(user.uid).get();

    return doc.data()?['username'] as String? ?? user.displayName ?? '';
  }

  // UPDATE USERNAME
  Future<void> updateUsername(String username) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No signed-in account.');
    }

    final cleanUsername = username.trim();

    await user.updateDisplayName(cleanUsername);

    await _firestore.collection('users').doc(user.uid).set({
      'username': cleanUsername,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // UPDATE CONTACT NUMBER
  Future<void> updatePhoneNumber(String phoneNumber) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No signed-in account.');
    }

    final cleanPhoneNumber = phoneNumber.trim();

    if (!RegExp(r'^09\d{9}$').hasMatch(cleanPhoneNumber)) {
      throw ArgumentError(
        'Contact number must be a valid 11-digit Philippine mobile number.',
      );
    }

    await _firestore.collection('users').doc(user.uid).set({
      'phoneNumber': cleanPhoneNumber,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // GET CONTACT NUMBER
  Future<String> getPhoneNumber() async {
    final user = _auth.currentUser;

    if (user == null) return '';

    final doc = await _firestore.collection('users').doc(user.uid).get();

    return doc.data()?['phoneNumber'] as String? ?? '';
  }

  // EMAIL CHANGE
  Future<void> requestEmailChange(String newEmail) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('No signed-in account.');
    }

    await user.verifyBeforeUpdateEmail(newEmail.trim());
  }

  // CHANGE PASSWORD
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;

    if (user == null || user.email == null) {
      throw Exception('No signed-in email account.');
    }

    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  // LINK GOOGLE ACCOUNT
  Future<void> linkGoogleAccount() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in before linking Google.');
    }

    if (isGoogleLinked) {
      throw Exception('A Google account is already linked to this account.');
    }

    final credential = await _getGoogleCredential();

    if (_auth.currentUser?.uid != user.uid) {
      throw Exception(
        'Your signed-in account changed. Please try linking again.',
      );
    }

    final result = await user.linkWithCredential(credential);
    final linkedUser = result.user;

    if (linkedUser == null) {
      throw Exception('Unable to link your Google account.');
    }

    await _firestore.collection('users').doc(linkedUser.uid).set({
      'email': linkedUser.email,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // DELETE ACCOUNT
  Future<void> deleteAccount(String currentPassword) async {
    final user = _auth.currentUser;

    if (user == null || user.email == null) {
      throw Exception('No signed-in email account.');
    }

    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);

    await _firestore.collection('users').doc(user.uid).delete();

    await user.delete();
  }

  // LOGOUT
  Future<void> logout() async {
    await _auth.signOut();

    if (_googleInitialized) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
  }
}
