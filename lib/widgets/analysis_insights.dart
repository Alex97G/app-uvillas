import 'dart:io';
import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../config/app_config.dart';
import '../services/auth_controller.dart';
import '../models/analysis_record.dart';
import '../models/ai_report.dart';
import '../services/ai_api_service.dart';
import '../services/storage_service.dart';
import '../utils/disease_info.dart';

class AnalysisInsights extends StatefulWidget {
  final AnalysisRecord record;
  final File imageFile;
  final StorageService? storage;
  final AiApiService? service;
  final String apiKey;
  const AnalysisInsights({
    super.key,
    required this.record,
    required this.imageFile,
    this.storage,
    this.service,
    this.apiKey = AppConfig.geminiApiKey,
  });
  @override
  State<AnalysisInsights> createState() => _AnalysisInsightsState();
}

class _AnalysisInsightsState extends State<AnalysisInsights> {
  late final AiApiService _api = widget.service ?? AiApiService();
  AiReport? _report;
  bool _loading = false;
  String? _error;
  String? _saveNotice;
  bool _autoAttempted = false;
  bool get _offline => SessionScope.maybeOf(context)?.offlineMode ?? false;
  @override
  void initState() {
    super.initState();
    _report = widget.record.aiReport;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_autoAttempted &&
        !_offline &&
        _report == null &&
        widget.apiKey.trim().isNotEmpty) {
      _autoAttempted = true;
      _generate();
    }
  }

  Future<void> _generate() async {
    if (_loading) return;
    if (_offline) return;
    if (widget.apiKey.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se configuró GEMINI_API_KEY.')),
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _saveNotice = null;
    });
    try {
      final report = await _api.generateReport(
        sampleName: widget.record.sampleType.displayName,
        label: widget.record.resultLabel,
        confidence: widget.record.confidence,
        geminiApiKey: widget.apiKey,
        imageFile: widget.imageFile,
      );
      if (!mounted) return;
      setState(() => _report = report);
      try {
        await widget.storage?.saveReport(widget.record.id, report);
      } catch (_) {
        if (mounted) {
          setState(
            () => _saveNotice =
                'La información está lista, pero no se pudo guardar en el historial.',
          );
        }
      }
    } on AiApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo completar la consulta. Puedes reintentar.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    if (widget.service == null) _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final general = DiseaseInfo.getInfo(widget.record.resultLabel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: AppColors.accent),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Información de la uvilla',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _offline
                    ? 'Modo sin conexión. Puedes consultar la información general y los informes guardados.'
                    : _report != null
                    ? 'Descripción y guía generadas con Gemini.'
                    : _loading
                    ? 'Gemini está revisando la fotografía y el resultado...'
                    : widget.apiKey.trim().isEmpty
                    ? 'Información general. Configura Gemini para completar la descripción de tu muestra.'
                    : 'Información general mientras se consulta Gemini.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              if (_loading) ...[
                const SizedBox(height: 14),
                const LinearProgressIndicator(),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.error)),
              ],
              if (_saveNotice != null) ...[
                const SizedBox(height: 12),
                Text(
                  _saveNotice!,
                  style: const TextStyle(color: AppColors.warning),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loading || _offline ? null : _generate,
                icon: const Icon(Icons.psychology_alt_outlined),
                label: Text(
                  _offline
                      ? 'Gemini requiere conexión'
                      : _loading
                      ? 'Consultando...'
                      : _report != null
                      ? 'Actualizar información'
                      : 'Consultar asistente',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _section(
          'Descripción',
          Icons.info_outline_rounded,
          Text(
            _report?.description ?? general.description,
            style: const TextStyle(height: 1.6, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 16),
        _section(
          'Síntomas',
          Icons.visibility_outlined,
          _list(
            _report?.symptoms ?? general.symptoms,
            'No se indican síntomas de enfermedad en esta respuesta.',
          ),
        ),
        const SizedBox(height: 16),
        _section(
          'Posibles causas',
          Icons.science_outlined,
          _list(
            _report?.possibleCauses ?? general.causes,
            'No se indican causas de enfermedad para esta categoría.',
          ),
        ),
        const SizedBox(height: 16),
        _section(
          'Recomendaciones',
          Icons.lightbulb_outline_rounded,
          _list(
            _report?.recommendations ?? general.recommendations,
            'Continúa observando tu cultivo.',
          ),
        ),
      ],
    );
  }

  Widget _list(List<String> values, String empty) => values.isEmpty
      ? Text(
          empty,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.6),
        )
      : Column(
          children: values
              .map(
                (text) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 7),
                        child: Icon(
                          Icons.circle,
                          size: 6,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          text,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
  Widget _section(String title, IconData icon, Widget child) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.primaryLight, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}
