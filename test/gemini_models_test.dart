import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/config/model_config.dart';
import 'package:uvillas/models/ai_report.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/services/ai_api_service.dart';
import 'package:uvillas/services/storage_service.dart';

const reportData = {
  'description': 'La uvilla presenta cambios que deben revisarse.',
  'symptoms': ['Manchas visibles'],
  'possible_causes': ['Posible estrés de la planta'],
  'recommendations': ['Revisar otra muestra'],
};
http.Response answer(Map<String, dynamic> data) => http.Response(
  jsonEncode({
    'candidates': [
      {
        'content': {
          'parts': [
            {'thought': true, 'text': 'No mostrar'},
            {'text': jsonEncode(data)},
          ],
        },
      },
    ],
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
void main() {
  test(
    'Las consultas de Gemini y nuevos análisis no pisan el historial',
    () async {
      final dir = await Directory.systemTemp.createTemp('uvilla_concurrent_');
      try {
        final storage = StorageService(directoryProvider: () async => dir);
        AnalysisRecord record(String id) => AnalysisRecord(
          id: id,
          date: DateTime.now(),
          sampleType: SampleType.fruto,
          imagePath: 'fruit.jpg',
          resultLabel: 'Fruto Sano',
          confidence: .94,
          isHealthy: true,
        );
        final report = AiReport.fromMap(reportData);
        await Future.wait([
          storage.saveRecord(record('a')),
          storage.saveRecord(record('b')),
          storage.saveReport('a', report),
        ]);
        expect((await storage.getAllRecords()).length, 2);
        expect(
          (await storage.getRecord('a'))!.aiReport!.description,
          report.description,
        );
        await Future.wait([
          storage.deleteRecord('a'),
          storage.saveReport('a', report),
        ]);
        final reloaded = StorageService(directoryProvider: () async => dir);
        expect((await reloaded.getAllRecords()).single.id, 'b');
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test('Cada parte usa solamente su par de modelo y etiquetas', () {
    final assets = ModelConfig.bySample.values
        .expand((c) => [c.modelPath, c.labelsPath])
        .toSet();
    for (final type in SampleType.values) {
      expect(
        ModelConfig.resolve(type, assets),
        same(ModelConfig.bySample[type]),
      );
    }
    expect(
      ModelConfig.resolve(SampleType.fruto, {
        ModelConfig.bySample[SampleType.hoja]!.modelPath,
        ModelConfig.bySample[SampleType.hoja]!.labelsPath,
      }),
      same(ModelConfig.combined),
    );
  });
  test(
    'El modelo actual sirve de respaldo y una pareja incompleta produce un error claro',
    () {
      expect(
        ModelConfig.resolve(SampleType.tallo, {}),
        same(ModelConfig.combined),
      );
      expect(
        () => ModelConfig.resolve(SampleType.hoja, {
          ModelConfig.bySample[SampleType.hoja]!.modelPath,
        }),
        throwsStateError,
      );
      expect(
        () => ModelConfig.resolve(SampleType.fruto, {
          ModelConfig.bySample[SampleType.fruto]!.labelsPath,
        }),
        throwsStateError,
      );
    },
  );
  test(
    'Gemini usa clave en cabecera y llena secciones estructuradas',
    () async {
      final api = AiApiService(
        client: MockClient((request) async {
          expect(request.url.query, isEmpty);
          expect(request.headers['x-goog-api-key'], 'test-key');
          final data = jsonDecode(request.body);
          expect(
            data['generationConfig']['responseFormat']['text']['mimeType'],
            'application/json',
          );
          expect(data['contents'][0]['parts'][0]['text'], contains('Uvilla'));
          return answer(reportData);
        }),
      );
      final report = await api.generateReport(
        sampleName: 'Hoja',
        label: 'Hoja Enferma',
        confidence: .91,
        geminiApiKey: 'test-key',
      );
      expect(report.description, reportData['description']);
      expect(report.symptoms, ['Manchas visibles']);
      expect(report.possibleCauses, ['Posible estrés de la planta']);
      api.dispose();
    },
  );
  test('Adjunta una fotografía JPEG reducida a Gemini', () async {
    final dir = await Directory.systemTemp.createTemp('uvilla_api_');
    final file = File('${dir.path}/image.png');
    await file.writeAsBytes(img.encodePng(img.Image(width: 1300, height: 100)));
    final api = AiApiService(
      client: MockClient((request) async {
        final inline = jsonDecode(
          request.body,
        )['contents'][0]['parts'][1]['inlineData'];
        expect(inline['mimeType'], 'image/jpeg');
        expect(
          img.decodeJpg(base64Decode(inline['data'] as String))!.width,
          1024,
        );
        return answer(reportData);
      }),
    );
    try {
      await api.generateReport(
        sampleName: 'Hoja',
        label: 'Hoja Enferma',
        confidence: .9,
        geminiApiKey: 'test-key',
        imageFile: file,
      );
    } finally {
      api.dispose();
      await dir.delete(recursive: true);
    }
  });
  test(
    'Una muestra sana permite listas vacías sin inventar síntomas',
    () async {
      final api = AiApiService(
        client: MockClient(
          (_) async => answer({
            'description': 'Categoría sana.',
            'symptoms': [],
            'possible_causes': [],
            'recommendations': [],
          }),
        ),
      );
      final report = await api.generateReport(
        sampleName: 'Fruto',
        label: 'Fruto Sano',
        confidence: .95,
        geminiApiKey: 'test-key',
      );
      expect(report.symptoms, isEmpty);
      expect(report.possibleCauses, isEmpty);
      api.dispose();
    },
  );
  test(
    'Gemini muestra error útil de cuota y valida respuestas incompletas',
    () async {
      final quota = AiApiService(
        client: MockClient((_) async => http.Response('{}', 429)),
      );
      await expectLater(
        quota.generateReport(
          sampleName: 'Tallo',
          label: 'Tallo Sano',
          confidence: .9,
          geminiApiKey: 'test-key',
        ),
        throwsA(
          isA<AiApiException>().having(
            (e) => e.message,
            'message',
            contains('límite'),
          ),
        ),
      );
      quota.dispose();
      final malformed = AiApiService(
        client: MockClient(
          (_) async => answer({'description': 'Sin campos obligatorios'}),
        ),
      );
      await expectLater(
        malformed.generateReport(
          sampleName: 'Tallo',
          label: 'Tallo Sano',
          confidence: .9,
          geminiApiKey: 'test-key',
        ),
        throwsA(isA<AiApiException>()),
      );
      malformed.dispose();
    },
  );
  test(
    'La respuesta de Gemini queda en historial y no cambia la clasificación',
    () async {
      final dir = await Directory.systemTemp.createTemp('uvilla_report_');
      try {
        final storage = StorageService(directoryProvider: () async => dir);
        final record = AnalysisRecord(
          id: 'report1',
          date: DateTime.now(),
          sampleType: SampleType.hoja,
          imagePath: 'photo.jpg',
          resultLabel: 'Hoja Enferma',
          confidence: .91,
          isHealthy: false,
        );
        await storage.saveRecord(record);
        final report = AiReport.fromMap(reportData);
        await storage.saveReport(record.id, report);
        final loaded = (await StorageService(
          directoryProvider: () async => dir,
        ).getAllRecords()).single;
        expect(loaded.aiReport!.description, report.description);
        expect(loaded.aiReport!.symptoms, report.symptoms);
        expect(loaded.resultLabel, 'Hoja Enferma');
        expect(loaded.confidence, .91);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
