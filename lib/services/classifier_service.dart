import 'dart:io';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:crypto/crypto.dart';
import '../config/constants.dart';
import '../config/model_config.dart';
import '../models/diagnosis_result.dart';

class _LoadedModel {
  final Interpreter interpreter;
  final List<String> labels;
  final ModelConfig config;
  final int width, height;
  final String version;
  _LoadedModel(
    this.interpreter,
    this.labels,
    this.config,
    this.width,
    this.height,
    this.version,
  );
}

class ClassifierService {
  final Map<String, _LoadedModel> _models = {};
  final Map<String, Future<_LoadedModel>> _pending = {};
  final Map<SampleType, _LoadedModel> _selected = {};
  Set<String>? _assets;
  bool _closed = false;
  bool get isInitialized => _models.isNotEmpty;
  List<String> get labels => _models.isEmpty
      ? const []
      : List.unmodifiable(_models.values.first.labels);
  String modelVersionFor(SampleType type) =>
      _selected[type]?.version ?? AppConstants.modelVersion;
  static List<String> parseLabels(String raw) => raw
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .map((line) => line.replaceFirst(RegExp(r'^\d+\s+'), ''))
      .toList();
  Future<void> initialize() async {
    await _forSample(SampleType.hoja);
  }

  Future<_LoadedModel> _forSample(SampleType type) async {
    if (_closed) throw StateError('El clasificador ya está cerrado.');
    _assets ??= (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets().toSet();
    final config = ModelConfig.resolve(type, _assets!);
    final loaded =
        _models[config.modelPath] ??
        await (_pending[config.modelPath] ??= _load(config));
    _selected[type] = loaded;
    return loaded;
  }

  Future<_LoadedModel> _load(ModelConfig config) async {
    Interpreter? interpreter;
    try {
      final labels = parseLabels(
        await rootBundle.loadString(config.labelsPath),
      );
      if (labels.isEmpty) {
        throw const FormatException('El archivo de etiquetas está vacío.');
      }
      final data = await rootBundle.load(config.modelPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      interpreter = Interpreter.fromBuffer(bytes);
      final input = interpreter.getInputTensor(0),
          output = interpreter.getOutputTensor(0);
      if (input.shape.length != 4 ||
          input.shape[0] != 1 ||
          input.shape[3] != 3 ||
          input.shape[1] <= 0 ||
          input.shape[2] <= 0 ||
          output.shape.join(',') != '1,${labels.length}' ||
          input.type != TensorType.float32 ||
          output.type != TensorType.float32) {
        throw StateError(
          'El modelo debe ser RGB float32, con una salida por cada etiqueta.',
        );
      }
      if (_closed) throw StateError('El clasificador ya está cerrado.');
      final loaded = _LoadedModel(
        interpreter,
        labels,
        config,
        input.shape[2],
        input.shape[1],
        sha256.convert(bytes).toString().substring(0, 16),
      );
      _models[config.modelPath] = loaded;
      return loaded;
    } catch (_) {
      interpreter?.close();
      rethrow;
    } finally {
      _pending.remove(config.modelPath);
    }
  }

  List<double> processImage(
    img.Image image, {
    int width = 224,
    int height = 224,
    double mean = 127.5,
    double std = 127.5,
  }) {
    if (std <= 0) {
      throw ArgumentError('La normalización debe tener un divisor positivo.');
    }
    final resized = img.copyResize(
      img.bakeOrientation(image),
      width: width,
      height: height,
    );
    final input = List<double>.filled(width * height * 3, 0);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pixel = resized.getPixel(x, y), index = (y * width + x) * 3;
        input[index] = (pixel.r - mean) / std;
        input[index + 1] = (pixel.g - mean) / std;
        input[index + 2] = (pixel.b - mean) / std;
      }
    }
    return input;
  }

  Future<List<DiagnosisResult>> classify({
    required File imageFile,
    required SampleType sampleType,
  }) async {
    final loaded = await _forSample(sampleType);
    final image = img.decodeImage(await imageFile.readAsBytes());
    if (image == null) {
      throw const FormatException('No se pudo leer la imagen.');
    }
    if (_closed) throw StateError('El clasificador ya está cerrado.');
    final input = processImage(
      image,
      width: loaded.width,
      height: loaded.height,
      mean: loaded.config.inputMean,
      std: loaded.config.inputStd,
    ).reshape([1, loaded.height, loaded.width, 3]);
    final output = List<double>.filled(
      loaded.labels.length,
      0,
    ).reshape([1, loaded.labels.length]);
    loaded.interpreter.run(input, output);
    final results = List.generate(
      loaded.labels.length,
      (i) => DiagnosisResult(
        label: loaded.labels[i],
        confidence: (output[0][i] as num).toDouble(),
        index: i,
      ),
    );
    if (results.any((r) => !r.confidence.isFinite)) {
      throw StateError('Resultados inválidos del modelo.');
    }
    results.sort((a, b) => b.confidence.compareTo(a.confidence));
    return results;
  }

  void dispose() {
    _closed = true;
    for (final model in _models.values) {
      model.interpreter.close();
    }
    _models.clear();
    _selected.clear();
  }
}
