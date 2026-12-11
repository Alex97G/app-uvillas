import 'dart:async';
import 'auth_fakes.dart';
import 'package:uvillas/services/auth_controller.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:image/image.dart' as img;
import 'package:uvillas/app.dart';
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/config/theme.dart';
import 'package:uvillas/config/model_config.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/models/diagnosis_result.dart';
import 'package:uvillas/services/classifier_service.dart';
import 'package:uvillas/services/camera_service.dart';
import 'package:uvillas/services/storage_service.dart';
import 'package:uvillas/screens/analysis_screen.dart';
import 'package:uvillas/screens/live_screen.dart';

class FakeClassifier extends ClassifierService {
  @override
  bool get isInitialized => true;
  @override
  Future<void> initialize() async {}
  @override
  Future<List<DiagnosisResult>> classify({
    required File imageFile,
    required SampleType sampleType,
  }) async => testResults;
}

class FakeCamera extends CameraService {
  final File image;
  FakeCamera(this.image);
  @override
  Future<File?> takePhoto() async => image;
  @override
  Future<File?> pickFromGallery() async => image;
}

class SeparateClassifier extends FakeClassifier {
  final Map<SampleType, List<DiagnosisResult>> resultsByType;
  SeparateClassifier(this.resultsByType);
  @override
  Future<List<DiagnosisResult>> classify({
    required File imageFile,
    required SampleType sampleType,
  }) async => resultsByType[sampleType]!;
  @override
  String modelVersionFor(SampleType type) => 'modelo-${type.name}';
}

final testResults = [
  const DiagnosisResult(label: 'Hoja Sana', confidence: .8, index: 2),
  ...List.generate(
    8,
    (i) => DiagnosisResult(
      label: 'Clase $i',
      confidence: .025,
      index: i >= 2 ? i + 1 : i,
    ),
  ),
];

void main() {
  Future<void> waitForResult(WidgetTester tester) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(AnalysisScreen).evaluate().isNotEmpty) return;
    }
    expect(find.byType(AnalysisScreen), findsOneWidget);
  }

  late Directory directory;
  late File image;
  late StorageService storage;
  late AuthController auth;
  late Map<SampleType, List<DiagnosisResult>> separatedResults;
  setUp(() async {
    await initializeDateFormatting('es');
    directory = await Directory.systemTemp.createTemp('uvilla_navigation_');
    image = File('${directory.path}/photo.png');
    await image.writeAsBytes(img.encodePng(img.Image(width: 24, height: 24)));
    // Decode the local fixture in the real I/O zone before widget tests use their fake clock.
    final decoded = Completer<void>();
    final stream = FileImage(image).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (_, sync) {
        if (!decoded.isCompleted) decoded.complete();
      },
      onError: (Object error, StackTrace? stack) {
        if (!decoded.isCompleted) decoded.completeError(error, stack);
      },
    );
    stream.addListener(listener);
    await decoded.future;
    stream.removeListener(listener);
    storage = StorageService(directoryProvider: () async => directory);
    await storage.initialize();
    auth = offlineAuth();
    await auth.initialize();
    separatedResults = {
      for (final type in SampleType.values)
        type:
            ClassifierService.parseLabels(
                  File(
                    ModelConfig.bySample[type]!.labelsPath,
                  ).readAsStringSync(),
                )
                .asMap()
                .entries
                .map(
                  (e) => DiagnosisResult(
                    label: e.value,
                    confidence: e.key == 0
                        ? .9
                        : .1 /
                              (type == SampleType.hoja
                                  ? 7
                                  : type == SampleType.fruto
                                  ? 6
                                  : 3),
                    index: e.key,
                  ),
                )
                .toList(),
    };
  });
  tearDown(() async {
    auth.dispose();
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        await directory.delete(recursive: true);
        break;
      } on FileSystemException {
        if (attempt == 4) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });
  testWidgets(
    'Hoja, fruto y tallo muestran y guardan únicamente sus propias clases',
    (tester) async {
      await tester.pumpWidget(
        UvillasApp(
          auth: auth,
          classifier: SeparateClassifier(separatedResults),
          storage: storage,
          camera: FakeCamera(image),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      for (final type in SampleType.values) {
        await tester.tap(find.text(type.displayName).first);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() async {
          await tester.tap(find.text('Tomar Fotografía'));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await waitForResult(tester);
        final screen = tester.widget<AnalysisScreen>(
          find.byType(AnalysisScreen),
        );
        expect(screen.sampleType, type);
        expect(
          screen.results.map((r) => r.label),
          separatedResults[type]!.map((r) => r.label),
        );
        expect(screen.record.modelVersion, 'modelo-${type.name}');
        expect(
          screen.results.length,
          type == SampleType.hoja
              ? 8
              : type == SampleType.fruto
              ? 7
              : 4,
        );
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      final records = (await tester.runAsync(() => storage.getAllRecords()))!;
      expect(records.length, 3);
      for (final record in records) {
        expect(
          record.results.map((r) => r.label),
          separatedResults[record.sampleType]!.map((r) => r.label),
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    },
  );
  testWidgets(
    'Foto abre resultados, conserva nueve clases y aparece en Historial',
    (tester) async {
      await tester.pumpWidget(
        UvillasApp(
          auth: auth,
          classifier: FakeClassifier(),
          storage: storage,
          camera: FakeCamera(image),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Uvilla AI'), findsWidgets);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Tomar Fotografía'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(AnalysisScreen), findsOneWidget);
      expect(find.text('Hoja Sana'), findsWidgets);
      expect(
        (await tester.runAsync(
          () => storage.getAllRecords(),
        ))!.single.results.length,
        9,
      );
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Icons.history_rounded));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Hoja Sana'), findsWidgets);
      await tester.tap(find.text('Hoja Sana').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(AnalysisScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    },
  );
  testWidgets(
    'Resultados en pantalla estrecha y asistente con clave no configurada',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final record = AnalysisRecord(
        id: 'screen',
        date: DateTime.now(),
        sampleType: SampleType.hoja,
        imagePath: image.path,
        resultLabel: 'Hoja Sana',
        confidence: .8,
        isHealthy: true,
        results: testResults,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: AnalysisScreen(
            imageFile: image,
            results: testResults,
            sampleType: SampleType.hoja,
            record: record,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.ensureVisible(find.text('Consultar asistente'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Consultar asistente'));
      await tester.pump();
      expect(find.text('No se configuró GEMINI_API_KEY.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    },
  );
  testWidgets(
    'Cámara en vivo mantiene una salida clara cuando no hay cámaras',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: LiveScreen(
            cameras: const [],
            classifier: FakeClassifier(),
            storage: storage,
            cameraService: FakeCamera(image),
            sampleType: SampleType.tallo,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Análisis en vivo'), findsOneWidget);
      expect(
        find.text('No se encontró ninguna cámara disponible.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    },
  );
}
