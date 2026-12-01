import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'app_store.dart';
import 'firebase_options.dart';

abstract interface class ChronosAuthService {
  Stream<ChronosUser?> get authStateChanges;

  Future<ChronosUser?> signInWithGoogle();

  Future<void> signOut();
}

class ChronosAuthException implements Exception {
  const ChronosAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirebaseAuthService implements ChronosAuthService {
  FirebaseAuthService._({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  static final FirebaseAuthService instance = FirebaseAuthService._();

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  Future<void>? _googleInitialization;

  @override
  Stream<ChronosUser?> get authStateChanges =>
      _auth.authStateChanges().map(_toChronosUser);

  Future<void> _initializeGoogleSignIn() =>
      _googleInitialization ??= _googleSignIn.initialize(
        serverClientId: ChronosFirebaseOptions.googleServerClientId,
      );

  @override
  Future<ChronosUser?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final result = await _auth.signInWithPopup(GoogleAuthProvider());
        return _toChronosUser(result.user);
      }

      if (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS) {
        throw const ChronosAuthException(
          'Google sign-in is configured for Android, iOS, and web.',
        );
      }

      await _initializeGoogleSignIn();
      final googleUser = await _googleSignIn.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const ChronosAuthException(
          'Google did not provide an ID token. Check the OAuth configuration.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await _auth.signInWithCredential(credential);
      return _toChronosUser(result.user);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw ChronosAuthException(
        error.description ?? 'Google sign-in could not be completed.',
      );
    } on FirebaseAuthException catch (error) {
      throw ChronosAuthException(_firebaseErrorMessage(error));
    }
  }

  @override
  Future<void> signOut() async {
    final wasGoogleUser = _auth.currentUser?.providerData.any(
          (provider) => provider.providerId == 'google.com',
        ) ??
        false;
    await _auth.signOut();

    if (!kIsWeb && wasGoogleUser) {
      await _initializeGoogleSignIn();
      await _googleSignIn.signOut();
    }
  }

  ChronosUser? _toChronosUser(User? user) {
    if (user == null) return null;
    return ChronosUser(
      id: user.uid,
      name: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : user.email ?? 'Google User',
      email: user.email ?? '',
    );
  }

  String _firebaseErrorMessage(FirebaseAuthException error) {
    return switch (error.code) {
      'account-exists-with-different-credential' =>
        'An account already exists with this email using another sign-in method.',
      'network-request-failed' =>
        'Could not reach the sign-in service. Check your internet connection.',
      'operation-not-allowed' =>
        'Google sign-in is not enabled for this Firebase project.',
      'invalid-credential' =>
        'Google could not verify this sign-in. Please try again.',
      _ => error.message ?? 'Google sign-in failed (${error.code}).',
    };
  }
}
