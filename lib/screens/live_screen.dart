import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../config/constants.dart';
import '../config/theme.dart';
import '../models/analysis_record.dart';
import '../models/diagnosis_result.dart';
import '../services/classifier_service.dart';
import '../services/storage_service.dart';
import '../services/camera_service.dart';
import '../utils/disease_info.dart';
import 'analysis_screen.dart';

class LiveScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  final ClassifierService classifier;
  final StorageService storage;
  final CameraService cameraService;
  final SampleType sampleType;
  const LiveScreen({
    super.key,
    required this.cameras,
    required this.classifier,
    required this.storage,
    required this.cameraService,
    required this.sampleType,
  });
  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> with WidgetsBindingObserver {
  CameraController? _camera;
  Timer? _timer;
  bool _capturing = false,
      _saving = false,
      _starting = false,
      _pausedByApp = false;
  String? _error;
  File? _frame;
  List<DiagnosisResult> _results = [];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _pausedByApp = true;
      _stop();
    } else if (_pausedByApp && !_saving) {
      _pausedByApp = false;
      _start();
    }
  }

  Future<void> _start() async {
    if (_starting || _camera != null || !mounted) return;
    if (widget.cameras.isEmpty) {
      setState(() => _error = 'No se encontró ninguna cámara disponible.');
      return;
    }
    _starting = true;
    setState(() => _error = null);
    final description = widget.cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );
    final camera = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    try {
      await camera.initialize();
      if (!mounted || _pausedByApp) {
        await camera.dispose();
        return;
      }
      setState(() => _camera = camera);
      _timer = Timer.periodic(
        const Duration(milliseconds: 800),
        (_) => _capture(),
      );
      _capture();
    } catch (_) {
      await camera.dispose();
      if (mounted) {
        setState(
          () => _error =
              'No se pudo iniciar la cámara. Revisa el permiso de cámara.',
        );
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _capture() async {
    final camera = _camera;
    if (_capturing ||
        _saving ||
        camera == null ||
        !camera.value.isInitialized) {
      return;
    }
    _capturing = true;
    File? captured;
    try {
      final shot = await camera.takePicture();
      captured = File(shot.path);
      final results = await widget.classifier.classify(
        imageFile: captured,
        sampleType: widget.sampleType,
      );
      if (!mounted || _camera != camera || _saving) {
        await captured.delete();
        return;
      }
      final previous = _frame;
      setState(() {
        _frame = captured;
        _results = List.unmodifiable(results);
        _error = null;
      });
      if (previous != null && previous.path != captured.path) {
        try {
          await previous.delete();
        } catch (_) {}
      }
    } catch (_) {
      if (captured != null && captured != _frame) {
        try {
          await captured.delete();
        } catch (_) {}
      }
      if (mounted && _camera == camera) {
        setState(
          () => _error =
              'No se pudo analizar esta captura. La cámara intentará de nuevo.',
        );
      }
    } finally {
      _capturing = false;
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _timer = null;
    final camera = _camera;
    _camera = null;
    if (mounted) setState(() {});
    try {
      await camera?.dispose();
    } catch (_) {}
  }

  Future<void> _showResult() async {
    if (_frame == null || _results.isEmpty || _saving) return;
    setState(() => _saving = true);
    final frame = _frame!;
    final results = List<DiagnosisResult>.unmodifiable(_results);
    await _stop();
    try {
      final photo = await widget.cameraService.saveImage(frame);
      final top = results.first;
      final record = AnalysisRecord(
        id: const Uuid().v4(),
        date: DateTime.now(),
        sampleType: widget.sampleType,
        imagePath: photo.path,
        resultLabel: top.label,
        confidence: top.confidence,
        isHealthy: top.isHealthy,
        results: results,
        modelVersion: widget.classifier.modelVersionFor(widget.sampleType),
      );
      try {
        await widget.storage.saveRecord(record);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo guardar el historial. El resultado está disponible.',
              ),
            ),
          );
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => AnalysisScreen(
            imageFile: photo,
            results: results,
            sampleType: widget.sampleType,
            record: record,
            storageService: widget.storage,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar la captura. Puedes reintentar.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _camera?.dispose();
    final frame = _frame;
    if (frame != null) frame.delete().catchError((_) => frame);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Análisis en vivo')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.sampleType.icon} ${widget.sampleType.displayName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: _camera != null && _camera!.value.isInitialized
                    ? CameraPreview(_camera!)
                    : Container(
                        color: AppColors.surfaceCard,
                        child: const Center(
                          child: Icon(
                            Icons.videocam_outlined,
                            size: 64,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!),
              ),
            if (_results.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _results.first.label,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: DiseaseInfo.getInfo(
                          _results.first.label,
                        ).severityColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('${_results.first.confidencePercent} de confianza'),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _results.isEmpty || _saving ? null : _showResult,
              icon: const Icon(Icons.analytics_outlined),
              label: Text(
                _saving ? 'Guardando...' : 'Ver resultado de esta captura',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving ? null : (_camera != null ? _stop : _start),
              icon: Icon(
                _camera != null
                    ? Icons.stop_circle_outlined
                    : Icons.videocam_outlined,
              ),
              label: Text(
                _camera != null ? 'Detener cámara' : 'Iniciar cámara',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
