import '../../core/errors/exceptions.dart';

/// The signed-in user, kept deliberately small so that swapping in Firebase's
/// `User` object later is a one-line mapping rather than a refactor.
class AuthUser {
  const AuthUser({required this.uid, required this.email, this.displayName});

  final String uid;
  final String email;
  final String? displayName;
}

/// Firebase Authentication — not configured yet.
///
/// The login and register screens exist in the project and validate their
/// input, but they do not sign anyone in. The app deliberately opens straight
/// on the dashboard: requiring a login before Firebase exists would make the
/// prototype unusable.
///
/// TO IMPLEMENT LATER
/// 1. Add `firebase_auth` to pubspec.yaml (after `firebase_core` is set up).
/// 2. Replace each `throw` with the `FirebaseAuth.instance` call shown below.
/// 3. Flip [isConfigured] to `true`.
/// 4. Wrap the app in an auth gate that shows `LoginScreen` when
///    [authStateChanges] emits null.
class FirebaseAuthDataSource {
  const FirebaseAuthDataSource();

  bool get isConfigured => false;

  /// The user currently signed in, or null. Always null for now.
  AuthUser? get currentUser => null;

  /// Emits on sign-in and sign-out.
  ///
  /// Emits a single `null` today so any future auth gate behaves correctly and
  /// simply treats the prototype as "signed out".
  ///
  /// Planned implementation:
  /// ```dart
  /// FirebaseAuth.instance.authStateChanges().map(_mapUser);
  /// ```
  Stream<AuthUser?> authStateChanges() => Stream<AuthUser?>.value(null);

  /// Planned implementation:
  /// ```dart
  /// final credential = await FirebaseAuth.instance
  ///     .signInWithEmailAndPassword(email: email, password: password);
  /// ```
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthException(
      'Sign-in is not available yet. Firebase Authentication has not been '
      'configured for this prototype.',
    );
  }

  /// Planned implementation:
  /// ```dart
  /// final credential = await FirebaseAuth.instance
  ///     .createUserWithEmailAndPassword(email: email, password: password);
  /// await credential.user?.updateDisplayName(displayName);
  /// ```
  Future<AuthUser> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    throw const AuthException(
      'Registration is not available yet. Firebase Authentication has not '
      'been configured for this prototype.',
    );
  }

  Future<void> signOut() async {
    // Nothing to sign out of yet, so this is a safe no-op rather than a throw:
    // a sign-out button should never show an error.
  }

  Future<void> sendPasswordResetEmail(String email) async {
    throw const AuthException('Password reset is not available yet.');
  }
}
