import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// La scena 3D del cubo, nella forma in cui la usano i Presenters ([IScene3D]).
///
/// Tiene il colore dei 54 sticker dell'ultimo stato mostrato e avvisa chi
/// ascolta quando cambia: [Cube3DRendererView] ridisegna il cubo a ogni avviso.
/// Parte con il cubo risolto, tenuto nell'orientazione standard.
class Cube3DRenderer extends ChangeNotifier implements IScene3D {
  Cube3DRenderer({CubeProjection? projection})
    : projection = projection ?? CubeProjection(),
      _stickerColors = _colorsOf(CubeState.solved, Orientation.standard);

  /// Da dove si guarda il cubo.
  final CubeProjection projection;

  /// I colori nell'ordine di Kociemba: le facce U, R, F, D, L, B nelle
  /// posizioni dell'utente e, dentro ogni faccia, le nove caselle.
  List<Color> _stickerColors;

  /// Il colore dello sticker [index] (da 0 a 8) della faccia in posizione
  /// [position]. Lancia [RangeError] se [index] è fuori da 0..8.
  Color stickerColor(Face position, int index) {
    RangeError.checkValueInInterval(index, 0, 8, 'index');
    return _stickerColors[position.index * 9 + index];
  }

  @override
  void showState(CubeState userState, Orientation orientation) {
    _stickerColors = _colorsOf(userState, orientation);
    notifyListeners();
  }

  /// I 54 colori di [userState] tenuto in [orientation].
  ///
  /// Lo sviluppo piatto dà, per ogni casella, la posizione a cui lo sticker
  /// appartiene da risolto. Il suo colore è quello del centro che sta in quella
  /// posizione, cioè della faccia del cubo che [Orientation.cubeFaceAt] ci
  /// trova.
  static List<Color> _colorsOf(CubeState userState, Orientation orientation) {
    final net = FlatNet.fromState(userState);
    return List.unmodifiable([
      for (final position in Face.values)
        for (final named in net.colorsOf(position))
          cubeFaceColors[orientation.cubeFaceAt(named)]!,
    ]);
  }
}

/// Il widget che mostra il cubo di un [Cube3DRenderer] e lo ridisegna a ogni
/// stato nuovo. Ha la forma di [Cube3DView]: un quadrato grande quanto la
/// larghezza disponibile.
class Cube3DRendererView extends StatelessWidget {
  const Cube3DRendererView({required this.renderer, super.key});

  final Cube3DRenderer renderer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: renderer,
      builder: (context, _) => Cube3DView(
        projection: renderer.projection,
        // Una funzione nuova a ogni costruzione, non un rimando a
        // renderer.stickerColor: il pittore ridisegna solo se la funzione è
        // cambiata, e due rimandi allo stesso metodo risultano uguali.
        stickerColor: (position, index) =>
            renderer.stickerColor(position, index),
      ),
    );
  }
}
