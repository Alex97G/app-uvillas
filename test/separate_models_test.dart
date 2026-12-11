import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uvillas/config/constants.dart';
import 'package:uvillas/config/model_config.dart';
import 'package:uvillas/models/diagnosis_result.dart';
import 'package:uvillas/services/classifier_service.dart';

const separateLabels = {
  SampleType.hoja: [
    'H_Pudricion_Dura',
    'H_Muerte_Descendente',
    'H_Moho_Blanco',
    'H_Marchitez_Bacterial',
    'H_Mancha_Gris',
    'H_Mancha_Grasienta',
    'H_Hoja_Sana',
    'H_Esclerotiniosis',
  ],
  SampleType.fruto: [
    'F.Pudricion Dura',
    'F.Muerte Descendente',
    'F.Moho Blanco',
    'F.Mancha Gris',
    'F.Mancha Grasienta',
    'F.Fruto Sano',
    'F.Escleroteniosis',
  ],
  SampleType.tallo: ['T.Sano', 'T.Dura', 'T.Blanco', 'T.Esclerotiniosis'],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Los tres pares están empaquetados y cada muestra tiene sus propias etiquetas',
    () async {
      final assets = (await AssetManifest.loadFromAssetBundle(
        rootBundle,
      )).listAssets().toSet();
      for (final type in SampleType.values) {
        final config = ModelConfig.resolve(type, assets);
        expect(config, same(ModelConfig.bySample[type]));
        expect(config, isNot(same(ModelConfig.combined)));
        expect(
          (await rootBundle.load(config.modelPath)).lengthInBytes,
          greaterThan(2000000),
        );
        final labels = ClassifierService.parseLabels(
          await rootBundle.loadString(config.labelsPath),
        );
        expect(labels, separateLabels[type]);
      }
    },
  );
  test('Reconoce las categorías sanas de los tres nuevos exports', () {
    for (final label in ['H_Hoja_Sana', 'F.Fruto Sano', 'T.Sano']) {
      expect(
        DiagnosisResult(label: label, confidence: .9, index: 0).isHealthy,
        isTrue,
      );
    }
  });
}
