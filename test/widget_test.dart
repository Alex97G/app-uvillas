import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/services/classifier_service.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/models/diagnosis_result.dart';
import 'package:uvillas/services/storage_service.dart';

void main() {
  test(
    'Lee las nueve etiquetas nuevas en el orden original, incluidos nombres abreviados',
    () {
      final labels = ClassifierService.parseLabels(
        File('assets/model/labels.txt').readAsStringSync(),
      );
      expect(labels, [
        'Fruto Sano',
        'Fruto Enferm...',
        'Hoja Sana',
        'Hoja Enferma',
        'Tallo Sano',
        'Tallo Enferm...',
        'Fruto inmadu...',
        'Fruto semima...',
        'Fruto Maduro',
      ]);
    },
  );
  test('Conserva RGB y normalización de -1 a 1', () {
    final image = img.Image(width: 224, height: 224)
      ..setPixelRgb(0, 0, 0, 127, 255);
    final values = ClassifierService().processImage(image);
    expect(values.length, 224 * 224 * 3);
    expect(values[0], -1);
    expect(values[1], closeTo(127 / 127.5 - 1, 1e-8));
    expect(values[2], 1);
  });
  test('Distingue maduración de fruto de categorías enfermas', () {
    const result = DiagnosisResult(
      label: 'Fruto semima...',
      confidence: .9,
      index: 7,
    );
    expect(result.isMaturity, isTrue);
    expect(result.isHealthy, isFalse);
  });
  test('Migra historial anterior sin cambiar sus probabilidades', () {
    final record = AnalysisRecord.fromMap({
      'id': 'old',
      'date': '2026-10-06T10:00:00',
      'sampleName': 'Hojas',
      'imagePath': 'old.jpg',
      'labels': ['Moho', 'Sanas'],
      'scores': [.2, .8],
    });
    expect(record.resultLabel, 'Sanas');
    expect(record.confidence, .8);
    expect(record.modelVersion, 'anterior');
    expect(record.results.map((r) => r.confidence), [.8, .2]);
  });
  test(
    'Historial guarda las nueve probabilidades y se recupera tras reiniciar el servicio',
    () async {
      final dir = await Directory.systemTemp.createTemp('uvilla_records_');
      try {
        final results = List.generate(
          9,
          (i) => DiagnosisResult(
            label: 'clase $i',
            confidence: i == 8 ? 0.8 : 0.025,
            index: i,
          ),
        );
        final record = AnalysisRecord(
          id: 'new',
          date: DateTime(2026, 10, 6),
          sampleType: SampleType.fruto,
          imagePath: 'saved.jpg',
          resultLabel: results.last.label,
          confidence: .8,
          isHealthy: false,
          results: results,
        );
        final storage = StorageService(directoryProvider: () async => dir);
        await storage.saveRecord(record);
        final reopened = StorageService(directoryProvider: () async => dir);
        final saved = (await reopened.getAllRecords()).single;
        expect(saved.results.length, 9);
        expect(saved.results.last.index, 8);
        expect(saved.modelVersion, AppConstants.modelVersion);
        await reopened.deleteRecord('new');
        expect(await reopened.getRecordCount(), 0);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
