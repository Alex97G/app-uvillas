import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'app.dart';
import 'package:intl/date_symbol_data_local.dart';
export 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');

  List<CameraDescription> cameras = [];

  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint("Error obteniendo cámaras: $e");
  }

  runApp(UvillasApp(cameras: cameras));
}
