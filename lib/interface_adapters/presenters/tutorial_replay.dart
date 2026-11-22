import 'dart:math' as math;

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/entities/sticker_tracker.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

/// Il tutorial di Old Pochmann sulla vista 3D, passo per passo e mossa per
/// mossa.
///
/// Mostra un passo alla volta ([step]): parte dal cubo di quel passo e ne
/// anima le mosse con il [Cube3DPresenter], nella forma del cubo. Dentro un
/// passo si può andare avanti ([stepForward]), indietro ([stepBack], che gira
/// la mossa al contrario) o saltare a un punto ([goTo]); tra i passi si va con
/// [nextStep], [previousStep] e [goToStep], che mostrano sempre il cubo
/// all'inizio del passo, di colpo e senza animazione.
///
/// Le mosse dei passi sono sempre di faccia e il cubo è tenuto con il bianco
/// in alto e il verde davanti, come lo mostra il presenter: dopo ogni mossa non
/// serve [Cube3DPresenter.realign]. Le caselle sono sempre quelle del cubo
/// tenuto così; chi mostra la vista 3D girata le porta nella sua vista con
/// [StickerCell.inView].
///
/// **Sticker seguiti.** Gli sticker in evidenza ([highlightedCells]) sono
/// scelti all'inizio e seguono i pezzi: dopo una mossa del passo stanno dove
/// la mossa ha portato lo sticker, non nella casella di prima. Partono da
/// quelli del passo e cambiano quando una parte ne sceglie altri (il setup e
/// l'algoritmo di una lettera).
///
/// **Lettere.** Ogni sticker ha la sua lettera ([letters]): quella del posto
/// in cui sta a cubo risolto, la stessa con cui l'app scrive le memo. La
/// lettera dipende solo dallo stato del cubo, quindi non cambia da un passo
/// all'altro e a cubo mescolato le lettere non sono in ordine.
///
/// **Tempi.** Come [Cube3DPresenter], non ha un orologio: chi riproduce a
/// ritmo continuo (la schermata, con un timer) chiede [delayBeforeNext],
/// aspetta quel tempo e chiama [stepForward]. Prima della prima mossa
/// l'attesa è [startDelay]; tra due mosse è [moveDelay] diviso per [speed],
/// ma mai meno di [minDelay], così a velocità alta le mosse restano visibili.
final class TutorialReplay {
  /// Crea il tutorial sopra [_presenter] con i passi [steps] (almeno uno) e
  /// mostra subito il primo, fermo all'inizio. Le lettere sopra gli sticker
  /// sono quelle di [scheme], o dello schema Speffz se manca.
  TutorialReplay(
    this._presenter,
    List<TutorialStep> steps, {
    this.startDelay = const Duration(milliseconds: 500),
    this.moveDelay = const Duration(milliseconds: 400),
    this.minDelay = const Duration(milliseconds: 150),
    double speed = 1,
    LetterScheme? scheme,
  }) : assert(steps.isNotEmpty, 'Il tutorial ha almeno un passo'),
       assert(speed > 0, 'La velocità deve essere positiva'),
       _steps = List<TutorialStep>.unmodifiable(steps),
       _speed = speed,
       _scheme = scheme ?? LetterScheme.speffz,
       _state = steps.first.start {
    goToStep(0);
  }

  final Cube3DPresenter _presenter;
  final List<TutorialStep> _steps;

  /// L'attesa prima della prima mossa di un passo.
  final Duration startDelay;

  /// L'attesa tra due mosse alla velocità 1.
  final Duration moveDelay;

  /// L'attesa più corta tra due mosse, qualunque sia la velocità.
  final Duration minDelay;

  final LetterScheme _scheme;

  double _speed;
  int _stepIndex = 0;
  int _position = 0;
  CubeState _state;

  /// I punti del passo mostrato in cui cambiano gli sticker in evidenza.
  List<_HighlightStart> _highlightStarts = const [];

  /// Le caselle in evidenza prima dell'ultima mossa mostrata.
  Set<StickerCell> _cellsBeforeMove = {};

  /// Tutti i passi, nell'ordine in cui si mostrano.
  List<TutorialStep> get steps => _steps;

  /// Quanti passi ha il tutorial.
  int get stepCount => _steps.length;

  /// Il numero del passo mostrato, da 0 a [stepCount] meno uno.
  int get stepIndex => _stepIndex;

  /// Il passo mostrato.
  TutorialStep get step => _steps[_stepIndex];

  /// Vero se il passo mostrato è il primo.
  bool get isFirstStep => _stepIndex == 0;

  /// Vero se il passo mostrato è l'ultimo.
  bool get isLastStep => _stepIndex == _steps.length - 1;

  /// Quante mosse del passo sono state mostrate, da 0 a [length].
  int get position => _position;

  /// Quante mosse ha il passo mostrato (zero se si limita a mostrare il cubo).
  int get length => step.moves.length;

  /// Vero se non è stata mostrata nessuna mossa del passo.
  bool get isAtStart => _position == 0;

  /// Vero se sono state mostrate tutte le mosse del passo.
  bool get isAtEnd => _position == length;

  /// Lo stato del cubo mostrato, nella forma del cubo.
  CubeState get state => _state;

  /// Le caselle da mettere in evidenza ora: dove stanno gli sticker che il
  /// passo, o la sua parte, ha messo in evidenza all'inizio, dopo le mosse
  /// mostrate fin qui. Sono nel riferimento del cubo.
  Set<StickerCell> get highlightedCells => _highlightedAt(_state);

  /// Le caselle in evidenza prima dell'ultima mossa mostrata con
  /// [stepForward] o [stepBack]. Finché la vista 3D gira quella mossa gli
  /// sticker sono ancora dove stavano prima, e sono queste le caselle da
  /// evidenziare. Dopo [goTo], [goToStep], [nextStep] e [previousStep] sono
  /// uguali a [highlightedCells].
  Set<StickerCell> get highlightedCellsBeforeMove => _cellsBeforeMove;

  /// La lettera dello schema sopra ogni sticker, tranne i centri: quella del
  /// posto in cui lo sticker sta a cubo risolto. Segue lo sticker nello stato
  /// mostrato, qualunque sia il passo, e quindi da mescolato le lettere non
  /// sono in ordine. Sono caselle nel riferimento del cubo.
  Map<StickerCell, String> get letters {
    final result = <StickerCell, String>{};
    for (final face in Face.values) {
      for (var index = 0; index < 9; index++) {
        final cell = StickerCell(face, index);
        final corner = cell.cornerPlace;
        final edge = cell.edgePlace;
        if (corner != null) {
          final sticker = _state.cornerStickerAt(corner);
          result[cell] = _scheme.letterOfCorner(sticker, Orientation.standard);
        } else if (edge != null) {
          final sticker = _state.edgeStickerAt(edge);
          result[cell] = _scheme.letterOfEdge(sticker, Orientation.standard);
        }
      }
    }
    return Map<StickerCell, String>.unmodifiable(result);
  }

  /// La velocità della riproduzione a ritmo continuo: 1 è quella normale.
  double get speed => _speed;

  set speed(double value) {
    assert(value > 0, 'La velocità deve essere positiva');
    _speed = value;
  }

  /// Quanto aspettare prima della mossa successiva del passo, o `null` se
  /// sono già state mostrate tutte.
  Duration? get delayBeforeNext {
    if (isAtEnd) {
      return null;
    }
    if (isAtStart) {
      return startDelay;
    }
    final scaled = Duration(
      microseconds: (moveDelay.inMicroseconds / _speed).round(),
    );
    return Duration(
      microseconds: math.max(scaled.inMicroseconds, minDelay.inMicroseconds),
    );
  }

  /// Mostra la mossa successiva del passo. Dà falso, senza fare niente, se
  /// sono già state mostrate tutte.
  bool stepForward() {
    if (isAtEnd) {
      return false;
    }
    final move = step.moves[_position];
    _cellsBeforeMove = highlightedCells;
    _presenter.showCubeMove(move);
    _state = _state.apply(move);
    _position++;
    return true;
  }

  /// Annulla l'ultima mossa mostrata, girandola al contrario. Dà falso, senza
  /// fare niente, se non ne è stata mostrata nessuna.
  bool stepBack() {
    if (isAtStart) {
      return false;
    }
    final move = step.moves[_position - 1].inverse;
    _cellsBeforeMove = highlightedCells;
    _presenter.showCubeMove(move);
    _state = _state.apply(move);
    _position--;
    return true;
  }

  /// Porta il passo dopo [position] mosse, di colpo e senza animazione; un
  /// numero fuori dal passo si porta all'inizio o alla fine. Con 0 è il cubo
  /// di partenza del passo.
  void goTo(int position) {
    final target = math.max(0, math.min(position, length));
    _state = step.start.applyAll(step.moves.take(target));
    _position = target;
    _cellsBeforeMove = highlightedCells;
    _presenter.showState(_state, Orientation.standard);
  }

  /// Mostra l'inizio del passo numero [index]; un numero fuori dai passi si
  /// porta al primo o all'ultimo.
  void goToStep(int index) {
    _stepIndex = math.max(0, math.min(index, _steps.length - 1));
    _highlightStarts = _highlightStartsOf(step);
    goTo(0);
  }

  /// Mostra l'inizio del passo successivo. Dà falso, senza fare niente, se il
  /// passo mostrato è l'ultimo.
  bool nextStep() {
    if (isLastStep) {
      return false;
    }
    goToStep(_stepIndex + 1);
    return true;
  }

  /// Mostra l'inizio del passo precedente. Dà falso, senza fare niente, se il
  /// passo mostrato è il primo.
  bool previousStep() {
    if (isFirstStep) {
      return false;
    }
    goToStep(_stepIndex - 1);
    return true;
  }

  /// Dove stanno in [state], lo stato dopo le mosse mostrate, gli sticker in
  /// evidenza: si parte dall'ultimo punto in cui sono stati scelti.
  Set<StickerCell> _highlightedAt(CubeState state) {
    var from = _highlightStarts.first;
    for (final candidate in _highlightStarts) {
      if (candidate.position <= _position) {
        from = candidate;
      }
    }
    return StickerTracker(from.state).follow(from.cells, state);
  }

  /// I punti in cui gli sticker in evidenza di [step] vengono scelti: l'inizio
  /// del passo e l'inizio di ogni parte che ne sceglie altri. Una parte che
  /// ne sceglie all'inizio del passo prende il posto di quelli del passo.
  static List<_HighlightStart> _highlightStartsOf(TutorialStep step) {
    final starts = [
      _HighlightStart(0, step.start, [
        for (final place in step.highlightedEdges) StickerCell.ofEdge(place),
        for (final place in step.highlightedCorners)
          StickerCell.ofCorner(place),
      ]),
    ];
    var position = 0;
    for (final part in step.parts) {
      if (part.hasHighlight) {
        if (starts.last.position == position) {
          starts.removeLast();
        }
        starts.add(
          _HighlightStart(
            position,
            step.start.applyAll(step.moves.take(position)),
            [
              for (final place in part.highlightedEdges)
                StickerCell.ofEdge(place),
              for (final place in part.highlightedCorners)
                StickerCell.ofCorner(place),
            ],
          ),
        );
      }
      position += part.moves.length;
    }
    return starts;
  }
}

/// Un punto di un passo in cui si scelgono gli sticker in evidenza: dopo
/// [position] mosse, con il cubo in [state], le [cells] da evidenziare.
final class _HighlightStart {
  const _HighlightStart(this.position, this.state, this.cells);

  final int position;
  final CubeState state;
  final List<StickerCell> cells;
}
