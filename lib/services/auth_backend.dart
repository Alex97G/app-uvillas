import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/auth_user.dart';

class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);
  @override
  String toString() => message;
}

abstract class AuthBackend {
  Future<void> initialize();
  AuthUser? get currentUser;
  Stream<AuthUser?> get userChanges;
  Future<AuthUser> signIn(String email, String password);
  Future<AuthUser> register(String name, String email, String password);
  Future<AuthUser> signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> signOut();
}

class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuth? _auth;
  bool _googleReady = false;
  FirebaseAuth get _firebase => _auth!;
  AuthUser? _map(User? user) => user == null
      ? null
      : AuthUser(id: user.uid, email: user.email, name: user.displayName);
  @override
  Future<void> initialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    _auth = FirebaseAuth.instance;
  }

  @override
  AuthUser? get currentUser => _map(_auth?.currentUser);
  @override
  Stream<AuthUser?> get userChanges => _firebase.authStateChanges().map(_map);
  Future<T> _request<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(switch (e.code) {
        'invalid-email' => 'Revisa el formato de tu correo electrónico.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'No se pudo ingresar con ese correo y contraseña.',
        'email-already-in-use' =>
          'Ese correo ya tiene una cuenta. Prueba iniciar sesión o recuperar la contraseña.',
        'weak-password' =>
          'Usa una contraseña más segura, de al menos 6 caracteres.',
        'network-request-failed' =>
          'Necesitas conexión para acceder a tu cuenta. También puedes continuar sin conexión.',
        'too-many-requests' =>
          'Se hicieron muchos intentos. Espera un momento y vuelve a probar.',
        'user-disabled' => 'Esta cuenta está deshabilitada.',
        'operation-not-allowed' =>
          'Este método de acceso todavía no está habilitado.',
        'account-exists-with-different-credential' =>
          'Este correo utiliza otro método de acceso. Inicia sesión con el método original.',
        _ => 'No se pudo completar el acceso. Intenta de nuevo.',
      });
    } on GoogleSignInException catch (e) {
      throw AuthFailure(switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          'Se canceló el acceso con Google.',
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'El acceso con Google todavía necesita configurarse.',
        _ =>
          'No se pudo ingresar con Google. Revisa tu conexión e inténtalo de nuevo.',
      });
    }
  }

  @override
  Future<AuthUser> signIn(String email, String password) => _request(() async {
    final result = await _firebase.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _map(result.user)!;
  });
  @override
  Future<AuthUser> register(
    String name,
    String email,
    String password,
  ) => _request(() async {
    final result = await _firebase.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    // The account is already created if updating the optional name fails.
    // Keep that successful session instead of inviting a duplicate registration.
    try {
      await result.user!.updateDisplayName(name);
    } on FirebaseAuthException {
      /* Profile can be completed later. */
    }
    return _map(_firebase.currentUser)!;
  });
  @override
  Future<AuthUser> signInWithGoogle() => _request(() async {
    if (kIsWeb) {
      final result = await _firebase.signInWithPopup(GoogleAuthProvider());
      return _map(result.user)!;
    }
    if (!_googleReady) {
      await GoogleSignIn.instance.initialize();
      _googleReady = true;
    }
    final googleUser = await GoogleSignIn.instance.authenticate();
    final idToken = googleUser.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure(
        'Google no pudo confirmar el acceso. Intenta de nuevo.',
      );
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final result = await _firebase.signInWithCredential(credential);
    return _map(result.user)!;
  });
  @override
  Future<void> resetPassword(String email) =>
      _request(() => _firebase.sendPasswordResetEmail(email: email));
  @override
  Future<void> signOut() async {
    await _request(() => _firebase.signOut());
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        /* Firebase is already signed out. */
      }
    }
  }
}
