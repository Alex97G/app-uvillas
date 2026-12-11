import 'package:flutter/material.dart';
import '../config/theme.dart';

class DiseaseInfo {
  final String name, description, severity;
  final List<String> symptoms, causes, recommendations;
  final Color severityColor;
  final IconData icon;
  const DiseaseInfo({
    required this.name,
    required this.description,
    required this.symptoms,
    required this.causes,
    required this.recommendations,
    required this.severity,
    required this.severityColor,
    required this.icon,
  });
  static DiseaseInfo getInfo(String label) {
    final text = label.toLowerCase();
    final healthy = text.contains('sano') || text.contains('sana');
    final maturity =
        text.contains('madur') ||
        text.contains('inmadu') ||
        text.contains('semima');
    return DiseaseInfo(
      name: label,
      description: healthy
          ? 'La imagen fue clasificada en una categoría sana de uvilla.'
          : maturity
          ? 'La imagen fue clasificada en un estado de maduración del fruto de uvilla.'
          : 'El modelo local asoció la imagen con la categoría «$label». Revisa la muestra para confirmar el resultado y determinar su causa.',
      symptoms: healthy
          ? ['No se detectó la categoría enferma como resultado principal.']
          : maturity
          ? ['Comprueba visualmente el estado del fruto.']
          : ['Revisa la muestra y registra los cambios visibles.'],
      causes: [
        'La clase del modelo describe la apariencia de la imagen; no determina la causa.',
      ],
      recommendations: healthy
          ? ['Continúa observando el cultivo y sus cambios.']
          : maturity
          ? [
              'Confirma el estado con una revisión del fruto antes de decidir su cosecha.',
            ]
          : [
              'Toma fotografías adicionales con buena luz.',
              'Solicita evaluación de un especialista agrícola antes de elegir un tratamiento.',
            ],
      severity: healthy
          ? 'Categoría sana'
          : maturity
          ? 'Maduración'
          : 'Revisar muestra',
      severityColor: healthy
          ? AppColors.success
          : maturity
          ? AppColors.secondary
          : AppColors.error,
      icon: healthy
          ? Icons.check_circle_rounded
          : maturity
          ? Icons.circle_rounded
          : Icons.search_rounded,
    );
  }
}
