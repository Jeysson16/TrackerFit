import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

final appAuthServiceProvider = Provider<AppAuthService>((ref) {
  return AppAuthService(FirebaseAuth.instance, FirebaseFirestore.instance);
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(appAuthServiceProvider).authStateChanges();
});

final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  return authState.maybeWhen(
    data: (user) => user,
    orElse: () => FirebaseAuth.instance.currentUser,
  );
});

final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(currentUserProvider)?.uid;
});

final currentUserEmailProvider = Provider<String?>((ref) {
  return ref.watch(currentUserProvider)?.email;
});

class AppAuthService {
  static const _usersCollection = 'users';
  static String get seedEmail => AppConfig.seedEmail;
  static String get seedPassword => AppConfig.seedPassword;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AppAuthService(this._auth, this._firestore);

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  String? get currentUserId => _auth.currentUser?.uid;

  Future<User> ensureSignedIn() async {
    final currentUser = _auth.currentUser;
    if (currentUser != null && currentUser.email == seedEmail) {
      await _upsertUserProfile(currentUser);
      return currentUser;
    }

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: seedEmail,
        password: seedPassword,
      );
      final user = credential.user!;
      await _upsertUserProfile(user);
      return user;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found' ||
          error.code == 'invalid-credential') {
        try {
          final credential = await _auth.createUserWithEmailAndPassword(
            email: seedEmail,
            password: seedPassword,
          );
          final user = credential.user!;
          await _upsertUserProfile(user);
          return user;
        } on FirebaseAuthException catch (createError) {
          if (createError.code == 'email-already-in-use') {
            final credential = await _auth.signInWithEmailAndPassword(
              email: seedEmail,
              password: seedPassword,
            );
            final user = credential.user!;
            await _upsertUserProfile(user);
            return user;
          }
          rethrow;
        }
      }
      rethrow;
    }
  }

  Future<void> _upsertUserProfile(User user) async {
    await _firestore.collection(_usersCollection).doc(user.uid).set({
      'email': user.email,
      'display_name': AppConfig.seedDisplayName,
      'role': AppConfig.userRole,
      'preferred_language': AppConfig.preferredLanguage,
      'updated_at': DateTime.now().toIso8601String(),
      'created_at': user.metadata.creationTime?.toIso8601String(),
    }, SetOptions(merge: true));
  }

  Future<void> signOut() => _auth.signOut();
}
