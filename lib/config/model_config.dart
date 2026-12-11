import 'constants.dart';

class ModelConfig {
  final String modelPath, labelsPath;
  final double inputMean, inputStd;
  const ModelConfig({
    required this.modelPath,
    required this.labelsPath,
    this.inputMean = 127.5,
    this.inputStd = 127.5,
  });
  static const combined = ModelConfig(
    modelPath: AppConstants.modelPath,
    labelsPath: AppConstants.labelsPath,
  );
  static const bySample = {
    SampleType.hoja: ModelConfig(
      modelPath: 'assets/models/hojas/model_unquant.tflite',
      labelsPath: 'assets/models/hojas/labels.txt',
    ),
    SampleType.fruto: ModelConfig(
      modelPath: 'assets/models/frutos/model_unquant.tflite',
      labelsPath: 'assets/models/frutos/labels.txt',
    ),
    SampleType.tallo: ModelConfig(
      modelPath: 'assets/models/tallos/model_unquant.tflite',
      labelsPath: 'assets/models/tallos/labels.txt',
    ),
  };
  static ModelConfig resolve(SampleType type, Set<String> assets) {
    final config = bySample[type]!;
    final hasModel = assets.contains(config.modelPath),
        hasLabels = assets.contains(config.labelsPath);
    if (hasModel != hasLabels) {
      throw StateError(
        'Para ${type.displayName.toLowerCase()} debes agregar tanto el modelo como labels.txt.',
      );
    }
    return hasModel ? config : combined;
  }
}
