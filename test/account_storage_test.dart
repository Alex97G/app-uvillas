import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/services/storage_service.dart';

void main() {
  test(
    'Cada cuenta tiene su historial; los análisis anteriores se conservan en el acceso sin cuenta',
    () async {
      final dir = await Directory.systemTemp.createTemp('uvilla_accounts_');
      try {
        AnalysisRecord record(String id) => AnalysisRecord(
          id: id,
          date: DateTime.now(),
          sampleType: SampleType.hoja,
          imagePath: 'saved.jpg',
          resultLabel: 'Hoja Sana',
          confidence: .9,
          isHealthy: true,
        );
        final guest = StorageService(directoryProvider: () async => dir);
        final ana = StorageService(
          directoryProvider: () async => dir,
          ownerId: 'ana',
        );
        final luis = StorageService(
          directoryProvider: () async => dir,
          ownerId: 'luis',
        );
        await guest.saveRecord(record('anterior'));
        await ana.saveRecord(record('ana1'));
        await luis.saveRecord(record('luis1'));
        expect((await guest.getAllRecords()).single.id, 'anterior');
        expect((await ana.getAllRecords()).single.id, 'ana1');
        expect((await luis.getAllRecords()).single.id, 'luis1');
        await ana.deleteAllRecords();
        expect(await ana.getAllRecords(), isEmpty);
        expect((await guest.getAllRecords()).single.id, 'anterior');
        expect((await luis.getAllRecords()).single.id, 'luis1');
        final restored = StorageService(
          directoryProvider: () async => dir,
          ownerId: 'luis',
        );
        expect((await restored.getAllRecords()).single.id, 'luis1');
      } finally {
        expect(dir.path, contains('uvilla_accounts_'));
        await dir.delete(recursive: true);
      }
    },
  );
}
