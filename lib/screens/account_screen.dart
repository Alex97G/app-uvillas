import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../services/auth_controller.dart';
import '../services/auth_backend.dart';

class AccountScreen extends StatelessWidget {
  final AuthController controller;
  const AccountScreen({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi cuenta')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const CircleAvatar(
          radius: 38,
          backgroundColor: AppColors.surfaceElevated,
          child: Icon(
            Icons.person_rounded,
            size: 42,
            color: AppColors.primaryLight,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          controller.isGuest
              ? 'Acceso sin cuenta'
              : controller.user?.name ?? 'Mi cuenta',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        if (controller.user?.email != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              controller.user!.email!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        const SizedBox(height: 28),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              controller.isGuest
                  ? 'Puedes analizar hojas, frutos y tallos y consultar tu historial sin crear una cuenta. La app recordará esta elección.'
                  : 'Tu sesión queda guardada para los próximos inicios. El historial de esta cuenta se conserva en este dispositivo.',
              style: const TextStyle(
                height: 1.6,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SwitchListTile.adaptive(
          title: const Text('Modo sin conexión'),
          subtitle: const Text(
            'Usar los modelos locales y pausar las consultas a Gemini.',
          ),
          value: controller.offlineMode,
          onChanged: controller.busy ? null : controller.setOfflineMode,
        ),
        if (controller.offlineMode)
          const ListTile(
            leading: Icon(Icons.offline_bolt_outlined),
            title: Text('Análisis local activo'),
            subtitle: Text(
              'Las consultas a Gemini están pausadas. Los informes guardados siguen disponibles.',
            ),
          ),
        const SizedBox(height: 14),
        const ListTile(
          leading: Icon(Icons.auto_awesome_rounded),
          title: Text('Gemini'),
          subtitle: Text(
            'Complementa el resultado con descripción, síntomas y posibles causas cuando usas la app en línea.',
          ),
        ),
        if (controller.persistenceNotice != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              controller.persistenceNotice!,
              style: const TextStyle(color: AppColors.warning),
            ),
          ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: controller.busy
              ? null
              : () async {
                  try {
                    await controller.signOut();
                  } on AuthFailure catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'No se pudo cambiar el acceso. Intenta de nuevo.',
                          ),
                        ),
                      );
                    }
                  }
                },
          icon: Icon(
            controller.isGuest ? Icons.login_rounded : Icons.logout_rounded,
          ),
          label: Text(
            controller.isGuest
                ? 'Ingresar o crear una cuenta'
                : 'Cerrar sesión',
          ),
        ),
      ],
    ),
  );
}
