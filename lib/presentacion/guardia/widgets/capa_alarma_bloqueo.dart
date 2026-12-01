// CAPA: PRESENTACIÓN — widget del guardia
// G-02 (D23 · R2): capa superior que oculta el router con Offstage + TickerMode mientras la alarma
// sobre el bloqueo está activa, y retiene el botón atrás antes de que llegue al RootBackButtonDispatcher.
// No navega ni llama a mostrarSobreBloqueo / soltarSobreBloqueo (eso es de LOGIC-02).

import 'package:flutter/material.dart';

import '../alarma_bloqueo.dart';
import 'vista_alarma_bloqueo.dart';

class CapaAlarmaBloqueo extends StatefulWidget {
  const CapaAlarmaBloqueo({
    super.key,
    required this.alarma,
    required this.child,
  });

  final AlarmaBloqueo alarma;
  final Widget child;

  @override
  State<CapaAlarmaBloqueo> createState() => _CapaAlarmaBloqueoState();
}

class _CapaAlarmaBloqueoState extends State<CapaAlarmaBloqueo> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Como CapaAlarmaBloqueo es ancestro del Router, queda registrado antes que RootBackButtonDispatcher.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async => widget.alarma.activa;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.alarma,
      builder: (context, _) {
        final activa = widget.alarma.activa;
        return Stack(
          children: [
            Offstage(
              offstage: activa,
              child: TickerMode(
                enabled: !activa,
                child: widget.child,
              ),
            ),
            if (activa) VistaAlarmaBloqueo(onVerAlerta: widget.alarma.verAlerta),
          ],
        );
      },
    );
  }
}
