import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/config/theme.dart';
import 'package:uvillas/models/ai_report.dart';
import 'package:uvillas/models/analysis_record.dart';
import 'package:uvillas/services/ai_api_service.dart';
import 'package:uvillas/widgets/analysis_insights.dart';

class FakeReportService extends AiApiService {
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
    expect(sampleName, SampleType.tallo.displayName);
    expect(label, 'Tallo Enfermo');
    expect(confidence, .92);
    return AiReport.fromMap({
      'description': 'Descripción de la muestra revisada.',
      'symptoms': ['Una lesión visible en el tallo.'],
      'possible_causes': ['Posible daño físico.'],
      'recommendations': ['Observar la evolución de la muestra.'],
    });
  }
}

void main() {
  testWidgets('Gemini completa automáticamente las secciones del resultado', (
    tester,
  ) async {
    final api = FakeReportService();
    addTearDown(api.dispose);
    final record = AnalysisRecord(
      id: 'tallo',
      date: DateTime.now(),
      sampleType: SampleType.tallo,
      imagePath: 'tallo.jpg',
      resultLabel: 'Tallo Enfermo',
      confidence: .92,
      isHealthy: false,
    );
    await tester.pumpWidget(
      MaterialApp(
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
    );
    await tester.pump();
    expect(api.calls, 1);
    expect(find.text('Actualizar información'), findsOneWidget);
    expect(find.text('Descripción de la muestra revisada.'), findsOneWidget);
    await tester.ensureVisible(find.text('Posible daño físico.'));
    expect(find.text('Una lesión visible en el tallo.'), findsOneWidget);
    expect(find.text('Posible daño físico.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
