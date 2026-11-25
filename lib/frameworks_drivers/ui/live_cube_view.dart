import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_touch_rotation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/live_cube_presenter.dart';

/// Il cubo connesso in 3D, che segue il cubo vero mossa per mossa.
///
/// Non decide niente: mostra la scena condivisa dell'app
/// ([liveCubeRendererProvider]) e, sotto, un messaggio quando quella scena non
/// è il cubo reale: con il cubo non connesso, oppure connesso ma di stato
/// sconosciuto. Il messaggio lo sceglie [LiveCubeStatus], che il
/// [LiveCubePresenter] aggiorna da solo.
///
/// Sotto il cubo ci sono i comandi per girare la sola vista con x, y, z e le
/// loro inverse e per ripristinarla ([ViewRotationControls]). Valgono sempre,
/// anche a cubo non connesso: girare la vista non tocca né lo stato né il cubo
/// vero, e la rotazione resta quando il cubo si muove. La vista si gira anche
/// con le dita al centro del cubo ([CubeTouchRotation]), e lì la pagina non
/// scorre.
///
/// Non porta da nessuna parte. Il pulsante per connettere il cubo lo offre la
/// schermata che contiene la vista (la schermata del cubo lo mette nella barra
/// del titolo), perché in un tentativo uscire dalla schermata lo interrompe.
/// Così ogni schermata che mostra il cubo vero in 3D usa la vista com'è.
///
/// Il tentativo cronometrato porta la vista nell'orientamento scelto da memo
/// ed esecuzione (`LiveCubePresenter.holdAs`): in quel caso il ripristino non
/// porta al bianco in alto e al verde davanti ma a quell'orientamento, e una
/// nota sotto il pulsante lo dice.
///
/// Senza lo stato noto il cubo è attenuato: la scena mostra l'ultimo stato che
/// ha avuto, e non va scambiata per il cubo che si ha in mano.
class LiveCubeView extends ConsumerWidget {
  const LiveCubeView({super.key});

  /// Quanto resta visibile il cubo quando non è il cubo reale.
  static const inactiveOpacity = 0.35;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final renderer = ref.watch(liveCubeRendererProvider);
    final presenter = ref.watch(liveCubePresenterProvider);
    return StreamBuilder<LiveCubeStatus>(
      stream: presenter.changes,
      initialData: presenter.status,
      builder: (context, snapshot) {
        final message = switch (snapshot.requireData) {
          LiveCubeStatus.following => null,
          LiveCubeStatus.unknownState => AppStrings.liveCubeUnknownState,
          LiveCubeStatus.disconnected => AppStrings.liveCubeDisconnected,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // L'Opacity c'è sempre, anche a piena luce, così la vista del
            // cubo resta lo stesso widget quando il messaggio compare e
            // sparisce, e non perde il suo ticker.
            Opacity(
              opacity: message == null ? 1.0 : inactiveOpacity,
              child: CubeTouchRotation(
                onRotate: presenter.rotateView,
                child: Cube3DRendererView(renderer: renderer),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.medium),
              Text(message, textAlign: TextAlign.center),
            ],
            const SizedBox(height: AppSpacing.medium),
            // Il presenter non ha un flusso per la rotazione della vista, ma
            // a ogni rotazione la scena cambia e avvisa: basta ascoltarla per
            // sapere se il ripristino serve.
            ListenableBuilder(
              listenable: renderer,
              builder: (context, child) {
                return ViewRotationControls(
                  isTurned: presenter.isViewTurned,
                  onRotate: presenter.rotateView,
                  onReset: presenter.resetView,
                  resetNote: presenter.hand == Orientation.standard
                      ? null
                      : AppStrings.viewResetNote(
                          orientationLabel(presenter.hand),
                        ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
