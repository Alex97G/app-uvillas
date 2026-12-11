import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auth_user.dart';
import 'auth_backend.dart';

abstract class SessionPreferences {
  Future<bool> read(String key);
  Future<void> write(String key, bool value);
}

class DeviceSessionPreferences implements SessionPreferences {
  final _prefs = SharedPreferencesAsync();
  @override
  Future<bool> read(String key) async => await _prefs.getBool(key) ?? false;
  @override
  Future<void> write(String key, bool value) => _prefs.setBool(key, value);
}

class AuthController extends ChangeNotifier {
  final AuthBackend backend;
  final SessionPreferences preferences;
  AuthController({AuthBackend? backend, SessionPreferences? preferences})
    : backend = backend ?? FirebaseAuthBackend(),
      preferences = preferences ?? DeviceSessionPreferences();
  static const guestKey = 'uvilla.guest_session';
  static const offlineKey = 'uvilla.offline_mode';
  bool initializing = true, available = false, busy = false;
  bool _guest = false, _offline = false, _disposed = false;
  AuthUser? user;
  String? persistenceNotice;
  StreamSubscription<AuthUser?>? _subscription;
  Future<void>? _initialization;
  bool get hasSession => _guest || user != null;
  bool get isGuest => _guest;
  bool get offlineMode => _offline;
  String get sessionKey => _guest ? 'guest' : user?.id ?? 'signed-out';
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() => _initialization ??= _initialize();
  Future<void> _initialize() async {
    try {
      _guest = await preferences.read(guestKey);
      _offline = await preferences.read(offlineKey);
    } catch (_) {
      persistenceNotice =
          'No se pudo recuperar la preferencia de acceso de este dispositivo.';
    }
    try {
      await backend.initialize();
      if (_disposed) return;
      available = true;
      if (!_guest) user = backend.currentUser;
      _subscription = backend.userChanges.listen(
        (value) {
          if (_guest || busy) return;
          user = value;
          _notify();
        },
        onError: (Object _) {
          /* Cached local session remains usable offline. */
        },
      );
    } catch (_) {
      available = false;
    }
    initializing = false;
    _notify();
  }

  Future<void> _remember(String key, bool value) async {
    try {
      await preferences.write(key, value);
    } catch (_) {
      persistenceNotice =
          'Puedes usar la app, pero no se pudo recordar esta preferencia para el próximo inicio.';
    }
  }

  Future<void> _access(Future<AuthUser> Function() action) async {
    if (!available) {
      throw const AuthFailure(
        'El acceso a cuentas todavía no está disponible. Puedes continuar sin conexión.',
      );
    }
    if (busy) return;
    busy = true;
    _notify();
    try {
      user = await action();
      _guest = false;
      _offline = false;
      await _remember(guestKey, false);
      await _remember(offlineKey, false);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> signIn(String email, String password) =>
      _access(() => backend.signIn(email.trim(), password));
  Future<void> register(String name, String email, String password) =>
      _access(() => backend.register(name.trim(), email.trim(), password));
  Future<void> signInWithGoogle() => _access(backend.signInWithGoogle);
  Future<void> resetPassword(String email) async {
    if (!available) {
      throw const AuthFailure(
        'La recuperación de cuentas todavía no está disponible.',
      );
    }
    if (busy) return;
    busy = true;
    _notify();
    try {
      await backend.resetPassword(email.trim());
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> continueOffline() async {
    if (busy) return;
    _guest = true;
    _offline = true;
    user = null;
    await _remember(guestKey, true);
    await _remember(offlineKey, true);
    _notify();
  }

  Future<void> setOfflineMode(bool value) async {
    _offline = value;
    await _remember(offlineKey, value);
    _notify();
  }

  Future<void> signOut() async {
    if (busy) return;
    busy = true;
    _notify();
    try {
      if (available) await backend.signOut();
      user = null;
      _guest = false;
      _offline = false;
      await _remember(guestKey, false);
      await _remember(offlineKey, false);
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}

class SessionScope extends InheritedNotifier<AuthController> {
  const SessionScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);
  static AuthController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()?.notifier;
}
