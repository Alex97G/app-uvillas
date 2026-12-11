import 'dart:async';
import 'package:uvillas/models/auth_user.dart';
import 'package:uvillas/services/auth_backend.dart';
import 'package:uvillas/services/auth_controller.dart';

class MemorySessionPreferences implements SessionPreferences {
  final Map<String, bool> values;
  MemorySessionPreferences([Map<String, bool>? values]) : values = values ?? {};
  @override
  Future<bool> read(String key) async => values[key] ?? false;
  @override
  Future<void> write(String key, bool value) async {
    values[key] = value;
  }
}

class FakeAuthBackend implements AuthBackend {
  bool configured;
  AuthUser? user;
  int signInCalls = 0, registerCalls = 0, googleCalls = 0, resetCalls = 0;
  String? lastEmail, lastPassword, lastName;
  AuthFailure? failure;
  final changes = StreamController<AuthUser?>.broadcast();
  FakeAuthBackend({this.configured = true, this.user});
  @override
  AuthUser? get currentUser => user;
  @override
  Stream<AuthUser?> get userChanges => changes.stream;
  @override
  Future<void> initialize() async {
    if (!configured) throw StateError('Sin configuración');
  }

  void _check() {
    if (failure != null) throw failure!;
  }

  @override
  Future<AuthUser> signIn(String email, String password) async {
    signInCalls++;
    lastEmail = email;
    lastPassword = password;
    _check();
    return user = AuthUser(id: 'user1', email: email, name: 'Ana');
  }

  @override
  Future<AuthUser> register(String name, String email, String password) async {
    registerCalls++;
    lastName = name;
    lastEmail = email;
    lastPassword = password;
    _check();
    return user = AuthUser(id: 'new-user', email: email, name: name);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    googleCalls++;
    _check();
    return user = const AuthUser(
      id: 'google-user',
      email: 'ana@example.com',
      name: 'Ana',
    );
  }

  @override
  Future<void> resetPassword(String email) async {
    resetCalls++;
    lastEmail = email;
    _check();
  }

  @override
  Future<void> signOut() async {
    _check();
    user = null;
    changes.add(null);
  }
}

AuthController offlineAuth() => AuthController(
  backend: FakeAuthBackend(configured: false),
  preferences: MemorySessionPreferences({
    AuthController.guestKey: true,
    AuthController.offlineKey: true,
  }),
);
