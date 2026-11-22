import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';

// I pezzi che le repliche della panoramica (card #77) hanno in comune. Le
// repliche non sono interattive: i pulsanti hanno un'azione che non fa niente
// e sono coperti dallo schema, che non li lascia toccare.

/// L'azione dei pulsanti delle repliche: non fa niente. Serve a tenerli
/// accesi, come nella schermata vera.
void noAction() {}

/// Lancia l'errore di una zona data a una replica che non è la sua.
Never wrongZone(OverviewZone zone) => throw ArgumentError.value(
  zone,
  'zone',
  'Non è una zona di questa schermata',
);

/// La barra del titolo di una schermata: la freccia per tornare indietro (non
/// nella schermata iniziale), il titolo e, se [hasBluetooth], il pulsante del
/// Bluetooth della vista del cubo.
///
/// Ha l'aspetto della barra vera, ma non ne è una: una barra vera dentro una
/// schermata scorrevole cambierebbe colore con lo scorrimento.
class OverviewBar extends StatelessWidget {
  const OverviewBar({
    required this.title,
    this.hasBack = true,
    this.hasBluetooth = false,
    super.key,
  });

  /// Il titolo della schermata.
  final String title;

  /// Se c'è la freccia per tornare indietro.
  final bool hasBack;

  /// Se c'è il pulsante del Bluetooth.
  final bool hasBluetooth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: kToolbarHeight,
      color: theme.colorScheme.surfaceContainer,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.small),
      child: Row(
        children: [
          if (hasBack)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.small),
              child: Icon(Icons.arrow_back),
            )
          else
            const SizedBox(width: AppSpacing.small),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (hasBluetooth)
            const IconButton(
              icon: Icon(Icons.bluetooth),
              tooltip: AppStrings.connectionOpen,
              onPressed: noAction,
            ),
        ],
      ),
    );
  }
}

/// Il cubo in 3D della vista vera, fermo sul cubo d'esempio
/// ([OverviewExample.cubeState]).
///
/// Ha una scena sua, che non c'entra con quella del cubo connesso, e la chiude
/// con la replica. Non si muove: nessuna mossa la anima.
class ExampleCube3D extends StatefulWidget {
  const ExampleCube3D({this.maxWidth = 280, super.key});

  /// La larghezza massima del cubo.
  final double maxWidth;

  @override
  State<ExampleCube3D> createState() => _ExampleCube3DState();
}

class _ExampleCube3DState extends State<ExampleCube3D> {
  late final Cube3DRenderer _renderer;

  @override
  void initState() {
    super.initState();
    _renderer = Cube3DRenderer()
      ..showState(OverviewExample.cubeState, Orientation.standard);
  }

  @override
  void dispose() {
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maxWidth),
        child: Cube3DRendererView(renderer: _renderer),
      ),
    );
  }
}

/// La tastiera della notazione vera, con le mosse [text] già scritte.
class ExampleNotation extends StatefulWidget {
  const ExampleNotation({
    required this.text,
    this.label = AppStrings.notationLabel,
    super.key,
  });

  /// Le mosse scritte nel campo.
  final String text;

  /// Il nome del campo.
  final String label;

  @override
  State<ExampleNotation> createState() => _ExampleNotationState();
}

class _ExampleNotationState extends State<ExampleNotation> {
  late final NotationInputState _state;

  @override
  void initState() {
    super.initState();
    _state = NotationInputState(widget.text);
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotationInput(state: _state, label: widget.label);
  }
}

/// La scelta dell'orientamento, con quello standard scelto: la domanda e
/// l'elenco chiuso.
class ReplicaOrientationPicker extends StatelessWidget {
  const ReplicaOrientationPicker({required this.label, super.key});

  /// La domanda sopra l'elenco.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        DropdownButton<Orientation>(
          isExpanded: true,
          value: Orientation.standard,
          items: [
            DropdownMenuItem(
              value: Orientation.standard,
              child: Text(orientationLabel(Orientation.standard)),
            ),
          ],
          onChanged: (_) {},
        ),
      ],
    );
  }
}

/// Una riga "etichetta e tempo", come nel risultato del tentativo e nella
/// revisione.
class ReplicaTimeRow extends StatelessWidget {
  const ReplicaTimeRow({
    required this.label,
    required this.time,
    this.style,
    super.key,
  });

  final String label;
  final Duration time;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.small / 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppSpacing.small),
          Text(formatAttemptTime(time), style: style),
        ],
      ),
    );
  }
}
