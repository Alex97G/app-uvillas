import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uvillas/config/theme.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/screens/auth_screen.dart';
import 'package:uvillas/services/auth_controller.dart';
import 'package:uvillas/services/ai_api_service.dart';
import 'package:uvillas/models/ai_report.dart';
import 'package:uvillas/widgets/analysis_insights.dart';
import 'auth_fakes.dart';

class CountingAi extends AiApiService {
  int calls = 0;
  @override
  Future<AiReport> generateReport({
    required String sampleName,
    required String label,
    required double confidence,
    required String geminiApiKey,
    File? imageFile,
  }) async {
    calls++;
    return AiReport.fromMap({
      'description': 'Informe de prueba',
      'symptoms': <String>[],
      'possible_causes': <String>[],
      'recommendations': <String>[],
    });
  }
}

void main() {
  Future<void> showAuth(WidgetTester tester, AuthController auth) async {
    await auth.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ListenableBuilder(
          listenable: auth,
          builder: (context, _) => AuthScreen(controller: auth),
        ),
      ),
    );
  }

  testWidgets(
    'Registro valida contraseña y envía correo, nombre y contraseña al servicio',
    (tester) async {
      final backend = FakeAuthBackend();
      final auth = AuthController(
        backend: backend,
        preferences: MemorySessionPreferences(),
      );
      addTearDown(auth.dispose);
      await showAuth(tester, auth);
      await tester.tap(find.text('Registrarme'));
      await tester.pump();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Ana');
      await tester.enterText(fields.at(1), 'ana@example.com');
      await tester.enterText(fields.at(2), 'secreto123');
      await tester.enterText(fields.at(3), 'distinta');
      await tester.ensureVisible(find.text('Crear cuenta'));
      await tester.tap(find.text('Crear cuenta'));
      await tester.pump();
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(backend.registerCalls, 0);
      await tester.ensureVisible(fields.at(3));
      await tester.enterText(fields.at(3), 'secreto123');
      await tester.ensureVisible(find.text('Crear cuenta'));
      await tester.tap(find.text('Crear cuenta'));
      await tester.pump();
      expect(backend.registerCalls, 1);
      expect(backend.lastName, 'Ana');
      expect(auth.hasSession, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('El botón Google utiliza autenticación Google', (tester) async {
    final backend = FakeAuthBackend();
    final auth = AuthController(
      backend: backend,
      preferences: MemorySessionPreferences(),
    );
    addTearDown(auth.dispose);
    await showAuth(tester, auth);
    await tester.ensureVisible(find.text('Continuar con Google'));
    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();
    expect(backend.googleCalls, 1);
    expect(auth.user!.id, 'google-user');
  });
  testWidgets(
    'Sin Firebase se puede entrar offline incluso en pantalla estrecha',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = AuthController(
        backend: FakeAuthBackend(configured: false),
        preferences: MemorySessionPreferences(),
      );
      addTearDown(auth.dispose);
      await showAuth(tester, auth);
      await tester.ensureVisible(find.text('Continuar sin conexión'));
      await tester.tap(find.text('Continuar sin conexión'));
      await tester.pump();
      expect(auth.hasSession, isTrue);
      expect(auth.isGuest, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Offline evita consultas automáticas y manuales a Gemini', (
    tester,
  ) async {
    final auth = offlineAuth();
    await auth.initialize();
    addTearDown(auth.dispose);
    final api = CountingAi();
    addTearDown(api.dispose);
    final record = AnalysisRecord(
      id: 'offline',
      date: DateTime.now(),
      sampleType: SampleType.hoja,
      imagePath: 'unused.jpg',
      resultLabel: 'Hoja Sana',
      confidence: .9,
      isHealthy: true,
    );
    await tester.pumpWidget(
      SessionScope(
        controller: auth,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AnalysisInsights(
                record: record,
                imageFile: File(record.imagePath),
                service: api,
                apiKey: 'test-key',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(api.calls, 0);
    expect(find.text('Gemini requiere conexión'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
    await auth.setOfflineMode(false);
    await tester.pump();
    await tester.pump();
    expect(api.calls, 1);
    expect(find.text('Actualizar información'), findsOneWidget);
  });
}
