import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/rotation_arrow.dart';

/// I comandi per girare la sola vista 3D: sei pulsanti per le rotazioni del
/// cubo intero (x, y, z e le loro inverse) e uno per ripristinare la vista.
///
/// Non conosce il presenter: dice che cosa è stato premuto con [onRotate] e
/// [onReset], e chi lo usa decide che cosa farne (la `LiveCubeView` li collega
/// al `LiveCubePresenter`). [isTurned] dice se la vista è girata: il
/// ripristino è premibile solo in quel caso. Se [resetNote] c'è, compare sotto
/// il ripristino: dice dove porta quando non porta al solito bianco in alto e
/// verde davanti.
///
/// Sotto il titolo un suggerimento ([AppStrings.viewRotationHint]) ricorda che
/// il cubo si gira anche con le dita (`CubeTouchRotation`): i gesti hanno lo
/// stesso effetto dei pulsanti.
///
/// I pulsanti hanno per scritta la mossa, come la scrive l'utente, e sotto la
/// scritta una freccia ([RotationArrow]) che mostra il verso del giro, per chi
/// non conosce la notazione. Per descrizione (tooltip e lettura dello
/// schermo) hanno "Ruotare la vista con x": la freccia è solo per chi vede.
/// Per un mezzo giro si premono due volte. Le rotazioni vanno a capo su uno
/// schermo stretto.
class ViewRotationControls extends StatelessWidget {
  const ViewRotationControls({
    required this.isTurned,
    required this.onRotate,
    required this.onReset,
    this.resetNote,
    super.key,
  });

  /// Vero se la vista è girata e il ripristino serve.
  final bool isTurned;

  /// Chiamata quando si preme una rotazione, con il suo asse e il suo giro.
  final void Function(RotationAxis axis, Turn turn) onRotate;

  /// Chiamata quando si preme il ripristino.
  final VoidCallback onReset;

  /// La nota sotto il ripristino; `null` se non serve.
  final String? resetNote;

  /// La chiave della nota sotto il ripristino.
  static const resetNoteKey = ValueKey('view-reset-note');

  /// La chiave del suggerimento sui gesti.
  static const hintKey = ValueKey('view-gesture-hint');

  /// Le sei rotazioni offerte, nell'ordine in cui compaiono: x, x', y, y', z,
  /// z'. Il verso è quello delle mosse (x gira come R, y come U, z come F).
  static const rotations = <RotationMove>[
    RotationMove(RotationAxis.x, Turn.clockwise),
    RotationMove(RotationAxis.x, Turn.counterclockwise),
    RotationMove(RotationAxis.y, Turn.clockwise),
    RotationMove(RotationAxis.y, Turn.counterclockwise),
    RotationMove(RotationAxis.z, Turn.clockwise),
    RotationMove(RotationAxis.z, Turn.counterclockwise),
  ];

  /// La scritta di una rotazione, come la scrive l'utente: `x`, `x'`.
  static String labelOf(RotationMove rotation) =>
      '${rotation.symbol}${rotation.turn.suffix}';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.viewRotationTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Text(
          AppStrings.viewRotationHint,
          key: hintKey,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            for (final rotation in rotations)
              Tooltip(
                message: AppStrings.viewRotate(labelOf(rotation)),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(52, 56),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  onPressed: () => onRotate(rotation.axis, rotation.turn),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(labelOf(rotation)),
                      RotationArrow(rotation: rotation),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        TextButton(
          onPressed: isTurned ? onReset : null,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.restart_alt),
              SizedBox(width: AppSpacing.small),
              Flexible(
                child: Text(AppStrings.viewReset, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
        if (resetNote case final note?)
          Text(
            note,
            key: resetNoteKey,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
