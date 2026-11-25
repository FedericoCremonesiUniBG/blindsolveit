import 'dart:math' as math;

import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_rotation_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// La scena 3D del cubo, nella forma in cui la usano i Presenters ([IScene3D]).
///
/// Tiene il colore dei 54 sticker dell'ultimo stato mostrato e avvisa chi
/// ascolta quando cambia: [Cube3DRendererView] ridisegna il cubo a ogni avviso.
/// Parte con il cubo risolto, tenuto nell'orientazione standard.
///
/// Una mossa ([animateMove]) è un giro che dura [moveDuration] e che avanza
/// solo quando qualcuno chiama [advance] con il tempo passato: il renderer non
/// ha un orologio, e [Cube3DRendererView] gli dà quello dei fotogrammi.
///
/// Una rotazione del cubo intero ([animateRotation]) dura [rotationDuration] e
/// avanza allo stesso modo. Una alla volta: una mossa che arriva mentre il
/// cubo gira, o una rotazione che arriva mentre gira un'altra, completa subito
/// quella in corso. Fa eccezione la rotazione che arriva durante una mossa:
/// aspetta che la mossa finisca e parte dopo, così la mossa si vede compiersi.
class Cube3DRenderer extends ChangeNotifier implements IScene3D {
  Cube3DRenderer({
    CubeProjection? projection,
    this.moveDuration = const Duration(milliseconds: 150),
    this.rotationDuration = const Duration(milliseconds: 250),
  }) : assert(moveDuration > Duration.zero),
       assert(rotationDuration > Duration.zero),
       projection = projection ?? CubeProjection(),
       _stickerColors = _colorsOf(CubeState.solved, Orientation.standard);

  /// Da dove si guarda il cubo.
  final CubeProjection projection;

  /// Quanto dura il giro di una mossa. È uguale per i quarti di giro e per i
  /// mezzi giri.
  final Duration moveDuration;

  /// Quanto dura la rotazione del cubo intero, qualunque sia il suo angolo. È
  /// più lunga di una mossa perché gira tutto il cubo e non uno strato.
  final Duration rotationDuration;

  /// Il modo in cui il giro prende e perde velocità.
  static const _curve = Curves.easeInOut;

  /// Lo stato mostrato, nel riferimento dell'utente. Con una mossa in corso è
  /// già quello che si avrà alla fine.
  CubeState _userState = CubeState.solved;

  Orientation _orientation = Orientation.standard;

  /// L'orientazione con cui è mostrato il cubo: quella dell'ultimo
  /// [showState], cioè come l'utente lo tiene e come la vista è girata. Le
  /// caselle del renderer ([stickerColor]) sono nel riferimento dell'utente;
  /// per portarci quelle del cubo vedi `StickerCell.inView`.
  Orientation get orientation => _orientation;

  /// I colori nell'ordine di Kociemba: le facce U, R, F, D, L, B nelle
  /// posizioni dell'utente e, dentro ogni faccia, le nove caselle. Con una
  /// mossa in corso sono quelli di prima della mossa.
  List<Color> _stickerColors;

  /// I colori che si avranno alla fine della mossa o della rotazione in corso.
  List<Color> _colorsAfterMove = const [];

  /// La mossa in corso. Con una mossa in corso non c'è una rotazione in corso.
  Move? _move;

  /// La rotazione del cubo intero in corso. Con una rotazione in corso non c'è
  /// una mossa in corso.
  _Rotation? _rotation;

  /// La rotazione che parte quando finisce la mossa in corso, se ce n'è una.
  _Rotation? _pendingRotation;

  /// Da quanto gira la mossa o la rotazione in corso.
  Duration _elapsed = Duration.zero;

  /// Il colore dello sticker [index] (da 0 a 8) della faccia in posizione
  /// [position]. Lancia [RangeError] se [index] è fuori da 0..8.
  ///
  /// Con una mossa in corso è il colore che lo sticker aveva prima della mossa:
  /// gli sticker dello strato che gira li portano con sé.
  Color stickerColor(Face position, int index) {
    RangeError.checkValueInInterval(index, 0, 8, 'index');
    return _stickerColors[position.index * 9 + index];
  }

  /// Se una mossa o una rotazione del cubo intero sta girando.
  bool get isAnimating => _move != null || _rotation != null;

  /// Lo strato che gira e a che punto è, o `null` se nessuna mossa è in corso.
  /// L'avanzamento segue [moveDuration] con una partenza e un arrivo dolci.
  LayerTurn? get turn {
    final move = _move;
    if (move == null) return null;
    final fraction = _elapsed.inMicroseconds / moveDuration.inMicroseconds;
    return LayerTurn(move, _curve.transform(math.min(1.0, fraction)));
  }

  /// Il cubo intero che gira e a che punto è, o `null` se nessuna rotazione è
  /// in corso. L'avanzamento segue [rotationDuration] con una partenza e un
  /// arrivo dolci. I colori ([stickerColor]) sono quelli di prima della
  /// rotazione: gli sticker girano insieme al cubo.
  CubeRotation3D? get rotation {
    final current = _rotation;
    if (current == null) return null;
    final fraction = _elapsed.inMicroseconds / rotationDuration.inMicroseconds;
    return CubeRotation3D(
      current.rotations,
      _curve.transform(math.min(1.0, fraction)),
    );
  }

  @override
  void showState(CubeState userState, Orientation orientation) {
    _userState = userState;
    _orientation = orientation;
    _stickerColors = _colorsOf(userState, orientation);
    _move = null;
    _rotation = null;
    _pendingRotation = null;
    _elapsed = Duration.zero;
    notifyListeners();
  }

  @override
  void animateMove(Move move) {
    _finishAll();
    _userState = _userState.apply(move);
    _colorsAfterMove = _colorsOf(_userState, _orientation);
    _move = move;
    _elapsed = Duration.zero;
    notifyListeners();
  }

  @override
  void animateRotation(
    List<RotationMove> rotations,
    CubeState userState,
    Orientation orientation,
  ) {
    if (rotations.isEmpty) {
      showState(userState, orientation);
      return;
    }
    final next = _Rotation(
      List<RotationMove>.unmodifiable(rotations),
      userState,
      orientation,
    );
    if (_move != null && _pendingRotation == null) {
      // Una mossa sta girando: la rotazione parte quando ha finito. Lo stato
      // mostrato resta quello della mossa, fino a quel momento.
      _pendingRotation = next;
      return;
    }
    _finishAll();
    _startRotation(next);
    notifyListeners();
  }

  /// Fa passare [delta] di tempo per la mossa o la rotazione in corso: se è
  /// finita, il cubo resta nello stato dopo la mossa o la rotazione (e parte la
  /// rotazione che aspettava la fine della mossa, se c'è). Non fa nulla se
  /// niente sta girando.
  void advance(Duration delta) {
    if (!isAnimating) return;
    _elapsed += delta;
    final duration = _move != null ? moveDuration : rotationDuration;
    if (_elapsed >= duration) _finishCurrent();
    notifyListeners();
  }

  /// Finisce la mossa o la rotazione in corso. Alla fine di una mossa parte la
  /// rotazione in attesa, se c'è.
  void _finishCurrent() {
    if (_move != null) {
      _finishMove();
      final waiting = _pendingRotation;
      _pendingRotation = null;
      if (waiting != null) _startRotation(waiting);
    } else if (_rotation != null) {
      _stickerColors = _colorsAfterMove;
      _rotation = null;
      _elapsed = Duration.zero;
    }
  }

  /// Completa subito tutto quello che gira e quello che aspetta di girare.
  void _finishAll() {
    while (isAnimating) {
      _finishCurrent();
    }
  }

  void _finishMove() {
    _stickerColors = _colorsAfterMove;
    _move = null;
    _elapsed = Duration.zero;
  }

  /// Fa partire [next]: da qui lo stato mostrato è già quello di arrivo, e i
  /// colori restano quelli di prima fino alla fine della rotazione.
  void _startRotation(_Rotation next) {
    _userState = next.userState;
    _orientation = next.orientation;
    _colorsAfterMove = _colorsOf(next.userState, next.orientation);
    _rotation = next;
    _elapsed = Duration.zero;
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
/// stato nuovo e a ogni fotogramma di una mossa o di una rotazione. Ha la forma
/// di [Cube3DView]: un quadrato grande quanto la larghezza disponibile.
///
/// Quando il renderer ha una mossa o una rotazione in corso il widget avvia un
/// `Ticker`, che a ogni fotogramma dice al renderer quanto tempo è passato
/// ([Cube3DRenderer.advance]), e lo ferma quando ha finito: un cubo fermo non
/// ridisegna nulla.
///
/// Con [highlight] (non vuoto) gli sticker che non ne fanno parte si vedono
/// scuriti, così quelli in evidenza risaltano. Le caselle sono quelle del
/// riferimento dell'utente, come i colori del renderer. Senza, o con un
/// insieme vuoto, il cubo ha tutti i suoi colori.
class Cube3DRendererView extends StatefulWidget {
  const Cube3DRendererView({required this.renderer, this.highlight, super.key});

  final Cube3DRenderer renderer;

  /// Le caselle da mettere in evidenza, o `null` per non evidenziare niente.
  final Set<StickerCell>? highlight;

  @override
  State<Cube3DRendererView> createState() => _Cube3DRendererViewState();
}

class _Cube3DRendererViewState extends State<Cube3DRendererView>
    with SingleTickerProviderStateMixin {
  late final _ticker = createTicker(_onTick);

  /// Il tempo del ticker all'ultimo fotogramma, per ricavare quello passato.
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.renderer.addListener(_startIfAnimating);
    _startIfAnimating();
  }

  @override
  void didUpdateWidget(Cube3DRendererView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.renderer != widget.renderer) {
      oldWidget.renderer.removeListener(_startIfAnimating);
      widget.renderer.addListener(_startIfAnimating);
      _startIfAnimating();
    }
  }

  @override
  void dispose() {
    widget.renderer.removeListener(_startIfAnimating);
    _ticker.dispose();
    super.dispose();
  }

  void _startIfAnimating() {
    if (widget.renderer.isAnimating && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    widget.renderer.advance(delta);
    if (!widget.renderer.isAnimating) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final renderer = widget.renderer;
    final given = widget.highlight;
    // Un insieme vuoto non mette in evidenza niente: il cubo resta com'è.
    final highlight = given == null || given.isEmpty ? null : given;
    return ListenableBuilder(
      listenable: renderer,
      builder: (context, _) => Cube3DView(
        projection: renderer.projection,
        turn: renderer.turn,
        rotation: renderer.rotation,
        // Una funzione nuova a ogni costruzione, non un rimando a
        // renderer.stickerColor: il pittore ridisegna solo se la funzione è
        // cambiata, e due rimandi allo stesso metodo risultano uguali.
        stickerColor: (position, index) {
          final color = renderer.stickerColor(position, index);
          if (highlight == null ||
              highlight.contains(StickerCell(position, index))) {
            return color;
          }
          return dimmedStickerColor(color);
        },
      ),
    );
  }
}

/// Una rotazione del cubo intero in corso o in attesa: le rotazioni per il
/// movimento e, per la fine, lo stato e l'orientazione da mostrare.
final class _Rotation {
  const _Rotation(this.rotations, this.userState, this.orientation);

  final List<RotationMove> rotations;
  final CubeState userState;
  final Orientation orientation;
}
