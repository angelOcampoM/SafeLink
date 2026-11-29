// CAPA: PRESENTACIÓN — widget del guardia
// G-02 (D23 · R2): vista neutra sobre la pantalla de bloqueo, sin datos personales ni de la alerta.
// Muestra solo el aviso genérico y el botón "Ver alerta"; no lee el alertaId ni desbloquea por su cuenta.

import 'package:flutter/material.dart';

import '../../comun/tema/theme.dart';

/// Pantalla neutra que cubre el router mientras el teléfono está bloqueado y hay una alarma activa.
class VistaAlarmaBloqueo extends StatelessWidget {
  const VistaAlarmaBloqueo({super.key, required this.onVerAlerta});

  final VoidCallback onVerAlerta;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return Material(
      color: AppColors.emergency,
      child: SafeArea(
        child: Padding(
          padding: AppSpacing.screen,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.notification_important_rounded,
                    size: AppSizes.iconXl,
                    color: AppColors.onAccent,
                  ),
                  AppSpacing.gapLg,
                  Semantics(
                    header: true,
                    child: Text(
                      'Alerta de emergencia cerca de ti',
                      textAlign: TextAlign.center,
                      style: t.headlineMedium?.copyWith(color: AppColors.onAccent),
                    ),
                  ),
                  AppSpacing.gapSm,
                  Text(
                    'Desbloquea el teléfono para ver los detalles.',
                    textAlign: TextAlign.center,
                    style: t.bodyLarge?.copyWith(color: AppColors.onAccent),
                  ),
                  AppSpacing.gapXl,
                  SizedBox(
                    width: double.infinity,
                    height: AppSizes.touchTarget,
                    child: FilledButton(
                      onPressed: onVerAlerta,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.background,
                        foregroundColor: AppColors.textPrimary,
                      ),
                      child: const Text('Ver alerta'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
