import '../config/constants.dart';
import 'diagnosis_result.dart';
import 'ai_report.dart';

class AnalysisRecord {
  final String id;
  final DateTime date;
  final SampleType sampleType;
  final String imagePath;
  final String resultLabel;
  final double confidence;
  final bool isHealthy;
  final String? notes;
  final List<DiagnosisResult> results;
  final String modelVersion;
  final AiReport? aiReport;
  const AnalysisRecord({
    required this.id,
    required this.date,
    required this.sampleType,
    required this.imagePath,
    required this.resultLabel,
    required this.confidence,
    required this.isHealthy,
    this.notes,
    this.aiReport,
    this.results = const [],
    this.modelVersion = AppConstants.modelVersion,
  });
  AnalysisRecord withReport(AiReport report) => AnalysisRecord(
    id: id,
    date: date,
    sampleType: sampleType,
    imagePath: imagePath,
    resultLabel: resultLabel,
    confidence: confidence,
    isHealthy: isHealthy,
    notes: notes,
    results: results,
    modelVersion: modelVersion,
    aiReport: report,
  );
  String get confidencePercent => '${(confidence * 100).toStringAsFixed(1)}%';
  List<DiagnosisResult> get savedResults => results.isNotEmpty
      ? results
      : [DiagnosisResult(label: resultLabel, confidence: confidence, index: 0)];
  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.millisecondsSinceEpoch,
    'sample_type': sampleType.index,
    'image_path': imagePath,
    'result_label': resultLabel,
    'confidence': confidence,
    'is_healthy': isHealthy ? 1 : 0,
    'notes': notes,
    'model_version': modelVersion,
    'ai_report': aiReport?.toMap(),
    'results': results
        .map(
          (r) => {
            'label': r.label,
            'confidence': r.confidence,
            'index': r.index,
          },
        )
        .toList(),
  };
  factory AnalysisRecord.fromMap(Map<String, dynamic> map) {
    if (map.containsKey('sampleName')) {
      final labels = List<String>.from(map['labels'] as List);
      final scores = (map['scores'] as List)
          .map((n) => (n as num).toDouble())
          .toList();
      final results = List.generate(
        labels.length,
        (i) =>
            DiagnosisResult(label: labels[i], confidence: scores[i], index: i),
      )..sort((a, b) => b.confidence.compareTo(a.confidence));
      return AnalysisRecord(
        id: map['id'] as String,
        date: DateTime.parse(map['date'] as String),
        sampleType: map['sampleName'] == 'Frutos'
            ? SampleType.fruto
            : map['sampleName'] == 'Tallos'
            ? SampleType.tallo
            : SampleType.hoja,
        imagePath: map['imagePath'] as String,
        resultLabel: results.first.label,
        confidence: results.first.confidence,
        isHealthy: results.first.isHealthy,
        results: results,
        modelVersion: 'anterior',
      );
    }
    return AnalysisRecord(
      id: map['id'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      sampleType: SampleType.values[map['sample_type'] as int],
      imagePath: map['image_path'] as String,
      resultLabel: map['result_label'] as String,
      confidence: (map['confidence'] as num).toDouble(),
      isHealthy: map['is_healthy'] == 1,
      notes: map['notes'] as String?,
      modelVersion: map['model_version'] as String? ?? 'anterior',
      aiReport: map['ai_report'] is Map
          ? AiReport.fromMap(Map<String, dynamic>.from(map['ai_report'] as Map))
          : null,
      results: ((map['results'] as List?) ?? [])
          .map(
            (r) => DiagnosisResult(
              label: r['label'] as String,
              confidence: (r['confidence'] as num).toDouble(),
              index: r['index'] as int,
            ),
          )
          .toList(),
    );
  }
}
