import 'dart:io';
import 'package:flutter/material.dart';

import '../config/constants.dart';
import '../config/theme.dart';
import '../models/analysis_record.dart';
import '../models/diagnosis_result.dart';
import '../utils/disease_info.dart';
import '../widgets/analysis_insights.dart';
import '../services/storage_service.dart';

class AnalysisScreen extends StatefulWidget {
  final File imageFile;
  final List<DiagnosisResult> results;
  final SampleType sampleType;
  final AnalysisRecord record;
  final StorageService? storageService;

  const AnalysisScreen({
    super.key,
    required this.imageFile,
    required this.results,
    required this.sampleType,
    required this.record,
    this.storageService,
  });

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen>
    with TickerProviderStateMixin {
  late AnimationController _slideController;
  late AnimationController _confidenceController;
  late Animation<double> _slideAnimation;
  late Animation<double> _confidenceAnimation;

  DiagnosisResult get topResult => widget.results.first;
  DiseaseInfo get diseaseInfo => DiseaseInfo.getInfo(topResult.label);

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _slideAnimation = CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    );

    _confidenceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _confidenceAnimation = Tween<double>(begin: 0.0, end: topResult.confidence)
        .animate(
          CurvedAnimation(
            parent: _confidenceController,
            curve: Curves.easeOutCubic,
          ),
        );

    _slideController.forward();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _confidenceController.forward();
    });
  }

  @override
  void dispose() {
    _slideController.dispose();
    _confidenceController.dispose();
    super.dispose();
  }

  Color get _confidenceColor {
    if (topResult.confidence >= AppConstants.highConfidence) {
      return topResult.isHealthy
          ? AppColors.success
          : topResult.isMaturity
          ? AppColors.secondary
          : AppColors.error;
    } else if (topResult.confidence >= AppConstants.mediumConfidence) {
      return AppColors.warning;
    }
    return AppColors.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          // Image header
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: AppColors.surface,
            leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    widget.imageFile,
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => const Center(
                      child: Icon(Icons.image_not_supported_rounded, size: 64),
                    ),
                  ),
                  // Gradient overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          AppColors.background.withValues(alpha: 0.8),
                          AppColors.background,
                        ],
                        stops: const [0.3, 0.7, 1.0],
                      ),
                    ),
                  ),
                  // Sample type badge
                  Positioned(
                    bottom: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.sampleType.icon,
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.sampleType.displayName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Results content
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _slideAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.2),
                  end: Offset.zero,
                ).animate(_slideAnimation),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.record.modelVersion == 'anterior' ||
                          widget.record.modelVersion ==
                              AppConstants.modelVersion) ...[
                        const Text('Análisis guardado con el modelo anterior.'),
                        const SizedBox(height: 12),
                      ],
                      // Main result card
                      _buildMainResultCard(),
                      const SizedBox(height: 20),

                      // Confidence meter
                      _buildConfidenceMeter(),
                      const SizedBox(height: 20),

                      // All probabilities
                      _buildAllProbabilities(),
                      const SizedBox(height: 20),

                      AnalysisInsights(
                        record: widget.record,
                        imageFile: widget.imageFile,
                        storage: widget.storageService,
                      ),
                      const SizedBox(height: 32),
                      // AI notice
                      _buildAiNotice(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainResultCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: topResult.isHealthy
            ? const LinearGradient(
                colors: [Color(0xFF06451C), Color(0xFF082A13)],
              )
            : LinearGradient(
                colors: [
                  topResult.isMaturity
                      ? const Color(0xFF384315)
                      : const Color(0xFF5A1D0F),
                  topResult.isMaturity
                      ? AppColors.surfaceCard
                      : const Color(0xFF2B100B),
                ],
              ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              (topResult.isHealthy
                      ? AppColors.success
                      : topResult.isMaturity
                      ? AppColors.secondary
                      : AppColors.error)
                  .withValues(alpha: 0.65),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _confidenceColor.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Status icon
          Icon(
            diseaseInfo.icon,
            size: 48,
            color: topResult.isHealthy ? AppColors.success : _confidenceColor,
          ),
          const SizedBox(height: 12),

          // Severity badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: diseaseInfo.severityColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: diseaseInfo.severityColor.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              diseaseInfo.severity,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: diseaseInfo.severityColor,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Disease name
          Text(
            topResult.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            topResult.isHealthy
                ? 'La imagen fue clasificada en una categoría sana.'
                : diseaseInfo.severity,
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildConfidenceMeter() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Nivel de Confianza',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              AnimatedBuilder(
                animation: _confidenceAnimation,
                builder: (context, child) {
                  return Text(
                    '${(_confidenceAnimation.value * 100).toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: _confidenceColor,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AnimatedBuilder(
              animation: _confidenceAnimation,
              builder: (context, child) {
                return LinearProgressIndicator(
                  value: _confidenceAnimation.value,
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(_confidenceColor),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _getConfidenceMessage(),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  String _getConfidenceMessage() {
    if (topResult.confidence >= AppConstants.highConfidence) {
      return '✅ Alta confianza — El modelo tiene certeza en este diagnóstico';
    } else if (topResult.confidence >= AppConstants.mediumConfidence) {
      return '⚠️ Confianza media — Se recomienda tomar otra foto o consultar un experto';
    } else {
      return '❓ Baja confianza — Intenta con una imagen más clara y mejor iluminada';
    }
  }

  Widget _buildAllProbabilities() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Todas las probabilidades',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          ...widget.results.map((result) {
            final isTop = result == topResult;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      result.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isTop ? FontWeight.w700 : FontWeight.w400,
                        color: isTop
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: result.confidence,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isTop
                              ? _confidenceColor
                              : AppColors.textMuted.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    child: Text(
                      result.confidencePercent,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isTop ? FontWeight.w700 : FontWeight.w400,
                        color: isTop ? _confidenceColor : AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAiNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: AppColors.info, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Información complementaria',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.info,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Puedes ampliar la información de este resultado '
                  'con un asistente de IA especializado.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
