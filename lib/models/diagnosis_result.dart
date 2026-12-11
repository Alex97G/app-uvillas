/// Represents a single classification result from the TFLite model.
class DiagnosisResult {
  final String label;
  final double confidence;
  final int index;

  const DiagnosisResult({
    required this.label,
    required this.confidence,
    required this.index,
  });

  /// Whether this result indicates a healthy sample
  bool get isHealthy =>
      label.toLowerCase().contains('sana') ||
      label.toLowerCase().contains('sano') ||
      label.toLowerCase().contains('healthy');

  bool get isMaturity =>
      label.toLowerCase().contains('inmadu') ||
      label.toLowerCase().contains('semima') ||
      label.toLowerCase().contains('madur');

  /// Confidence as a percentage string
  String get confidencePercent => '${(confidence * 100).toStringAsFixed(1)}%';

  @override
  String toString() =>
      'DiagnosisResult(label: $label, confidence: $confidencePercent)';
}
