import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
//firestore authorization, do NOT touch
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // REGISTER FUNCTIONr
  Future<String?> registerUser({
    required String email,
    required String password,
  }) async {
    try {

      final userCredential =
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // CREATE USER DOCUMENT
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .set({

        'username': email.split('@')[0],

        'email': email,

        'role': 'user',

        'xp': 0,

        'level': 1,

        'streak': 0,

        'photoUrl': '',

        'createdAt': Timestamp.now(),
      });

      return null;

    } on FirebaseAuthException catch (e) {
      return e.message;
    }
  }

  // LOGIN
  Future<String?> loginUser({
    required String email,
    required String password,
  }) async {
    try {

      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      return null;

    } on FirebaseAuthException catch (e) {
      return e.message;
    }
  }
}