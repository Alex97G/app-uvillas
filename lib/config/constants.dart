class AppConstants {
  static const modelPath = 'assets/model/model_unquant.tflite';
  static const labelsPath = 'assets/model/labels.txt';
  static const modelVersion = '01cefc71161ab6e0';
  static const modelInputSize = 224;
  static const highConfidence = 0.80;
  static const mediumConfidence = 0.50;
  static const lowConfidence = 0.30;
  static const appName = 'Uvilla AI';
  static const appVersion = '1.0.0';
  static const appTagline = 'Análisis inteligente para tus uvillas';
}

enum SampleType {
  hoja,
  fruto,
  tallo;

  String get displayName => switch (this) {
    SampleType.hoja => 'Hoja',
    SampleType.fruto => 'Fruto',
    SampleType.tallo => 'Tallo',
  };
  String get icon => switch (this) {
    SampleType.hoja => '🍃',
    SampleType.fruto => '🟠',
    SampleType.tallo => '🌿',
  };
}
