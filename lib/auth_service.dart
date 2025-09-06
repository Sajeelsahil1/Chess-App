import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
  );

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Stream of authentication state changes
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  // Sign up with email and password
  Future<(User? user, String? error)> signUp(String email, String password, String displayName) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      User? user = result.user;
      if (user != null) {
        await user.updateDisplayName(displayName);
        await user.reload();
        user = _auth.currentUser; // Refresh user object
        await _firestore.collection('users').doc(user!.uid).set({
          'displayName': displayName,
          'email': email,
          'gamesPlayed': 0,
          'wins': 0,
          'losses': 0,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      return (user, null);
    } catch (e) {
      return (null, e.toString());
    }
  }

  // Sign in with email and password
  Future<(User? user, String? error)> signIn(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return (result.user, null);
    } catch (e) {
      return (null, e.toString());
    }
  }

  // Sign in with Google
  Future<(User? user, String? error)> signInWithGoogle() async {
    try {
      // Trigger the Google Sign-In flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        return (null, "Google Sign-In cancelled");
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with the Google credential
      UserCredential result = await _auth.signInWithCredential(credential);
      User? user = result.user;

      if (user != null) {
        // Check if user exists in Firestore, if not, create a new user document
        final userDoc = await _firestore.collection('users').doc(user.uid).get();
        if (!userDoc.exists) {
          await _firestore.collection('users').doc(user.uid).set({
            'displayName': user.displayName ?? 'User_${user.uid.substring(0, 8)}',
            'email': user.email,
            'gamesPlayed': 0,
            'wins': 0,
            'losses': 0,
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }
      return (user, null);
    } catch (e) {
      return (null, e.toString());
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _googleSignIn.signOut(); // Sign out from Google
    await _auth.signOut(); // Sign out from Firebase
  }

  // Update display name
  Future<(bool success, String? error)> updateDisplayName(String newName) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        await user.updateDisplayName(newName);
        await user.reload();
        user = _auth.currentUser;
        await _firestore.collection('users').doc(user!.uid).update({
          'displayName': newName,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return (true, null);
      }
      return (false, "No user is signed in");
    } catch (e) {
      return (false, e.toString());
    }
  }

  // Get user data
  Future<(Map<String, dynamic>? data, String? error)> getUserData() async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        DocumentSnapshot doc = await _firestore.collection('users').doc(user.uid).get();
        return (doc.data() as Map<String, dynamic>?, null);
      }
      return (null, "No user is signed in");
    } catch (e) {
      return (null, e.toString());
    }
  }
}