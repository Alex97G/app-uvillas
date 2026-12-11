class AiReport {
  final String description;
  final List<String> symptoms, possibleCauses, recommendations;
  final DateTime generatedAt;
  final String model;
  AiReport({
    required this.description,
    required List<String> symptoms,
    required List<String> possibleCauses,
    required List<String> recommendations,
    required this.generatedAt,
    required this.model,
  }) : symptoms = List.unmodifiable(symptoms),
       possibleCauses = List.unmodifiable(possibleCauses),
       recommendations = List.unmodifiable(recommendations);
  factory AiReport.fromMap(Map<String, dynamic> data) {
    final description = data['description'];
    if (description is! String || description.trim().isEmpty) {
      throw const FormatException('Descripción inválida de Gemini.');
    }
    List<String> values(String key) {
      final list = data[key];
      if (list is! List || list.any((item) => item is! String)) {
        throw FormatException('Campo inválido: $key');
      }
      return list
          .cast<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .take(12)
          .toList();
    }

    return AiReport(
      description: description.trim(),
      symptoms: values('symptoms'),
      possibleCauses: values('possible_causes'),
      recommendations: values('recommendations'),
      generatedAt:
          DateTime.tryParse(data['generated_at'] as String? ?? '') ??
          DateTime.now(),
      model: data['model'] as String? ?? 'Gemini',
    );
  }
  Map<String, dynamic> toMap() => {
    'description': description,
    'symptoms': symptoms,
    'possible_causes': possibleCauses,
    'recommendations': recommendations,
    'generated_at': generatedAt.toIso8601String(),
    'model': model,
  };
}
