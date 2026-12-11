import 'package:flutter_test/flutter_test.dart';
import 'package:uvillas/models/auth_user.dart';
import 'package:uvillas/services/auth_controller.dart';
import 'package:uvillas/services/auth_backend.dart';
import 'auth_fakes.dart';

void main() {
  test(
    'El invitado puede activar Gemini sin cuenta y conserva esa elección',
    () async {
      final prefs = MemorySessionPreferences();
      final auth = AuthController(
        backend: FakeAuthBackend(configured: false),
        preferences: prefs,
      );
      await auth.initialize();
      await auth.continueOffline();
      await auth.setOfflineMode(false);
      expect(auth.isGuest, isTrue);
      expect(auth.offlineMode, isFalse);
      final restored = AuthController(
        backend: FakeAuthBackend(configured: false),
        preferences: prefs,
      );
      await restored.initialize();
      expect(restored.isGuest, isTrue);
      expect(restored.offlineMode, isFalse);
      auth.dispose();
      restored.dispose();
    },
  );
  test(
    'El acceso offline se recuerda aun sin Firebase y no intenta autenticar',
    () async {
      final prefs = MemorySessionPreferences();
      final backend = FakeAuthBackend(configured: false);
      final first = AuthController(backend: backend, preferences: prefs);
      await first.initialize();
      expect(first.available, isFalse);
      expect(first.hasSession, isFalse);
      await first.continueOffline();
      expect(first.hasSession, isTrue);
      expect(first.offlineMode, isTrue);
      final restored = AuthController(
        backend: FakeAuthBackend(configured: false),
        preferences: prefs,
      );
      await restored.initialize();
      expect(restored.isGuest, isTrue);
      expect(restored.hasSession, isTrue);
      expect(backend.signInCalls + backend.googleCalls, 0);
      first.dispose();
      restored.dispose();
    },
  );
  test(
    'La sesión guardada entra sin pedir correo ni contraseña y recuerda offline',
    () async {
      final backend = FakeAuthBackend(
        user: const AuthUser(id: 'saved', email: 'ana@example.com'),
      );
      final prefs = MemorySessionPreferences({AuthController.offlineKey: true});
      final auth = AuthController(backend: backend, preferences: prefs);
      await auth.initialize();
      expect(auth.hasSession, isTrue);
      expect(auth.isGuest, isFalse);
      expect(auth.user!.id, 'saved');
      expect(auth.offlineMode, isTrue);
      expect(backend.signInCalls, 0);
      await auth.setOfflineMode(false);
      expect(auth.offlineMode, isFalse);
      expect(prefs.values[AuthController.offlineKey], isFalse);
      auth.dispose();
    },
  );
  test(
    'Correo, registro y Google establecen sesiones y salir borra la entrada automática',
    () async {
      final backend = FakeAuthBackend();
      final prefs = MemorySessionPreferences();
      final auth = AuthController(backend: backend, preferences: prefs);
      await auth.initialize();
      await auth.signIn(' ana@example.com ', 'secreto ');
      expect(backend.lastEmail, 'ana@example.com');
      expect(backend.lastPassword, 'secreto ');
      expect(auth.user!.id, 'user1');
      expect(auth.offlineMode, isFalse);
      await auth.signOut();
      expect(auth.hasSession, isFalse);
      await auth.register(' Ana ', ' nueva@example.com ', 'secreto');
      expect(backend.lastName, 'Ana');
      expect(auth.user!.id, 'new-user');
      await auth.signOut();
      await auth.signInWithGoogle();
      expect(auth.user!.id, 'google-user');
      await auth.signOut();
      expect(auth.hasSession, isFalse);
      expect(prefs.values[AuthController.guestKey], isFalse);
      auth.dispose();
    },
  );
  test('Un fallo de Google no crea una sesión local falsa', () async {
    final backend = FakeAuthBackend()..failure = const AuthFailure('Cancelado');
    final auth = AuthController(
      backend: backend,
      preferences: MemorySessionPreferences(),
    );
    await auth.initialize();
    await expectLater(auth.signInWithGoogle(), throwsA(isA<AuthFailure>()));
    expect(auth.hasSession, isFalse);
    expect(auth.busy, isFalse);
    auth.dispose();
  });
}
