import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

/// La riproduzione di una solve sulla vista 3D, mossa per mossa.
///
/// Parte dal cubo come l'utente lo ha preso dopo lo scramble e mostra le mosse
/// dell'esecuzione, nell'ordine in cui sono state fatte, con il
/// [Cube3DPresenter] nella forma del cubo: la faccia che gira è quella con il
/// centro della mossa, e il cubo è tenuto come dice l'orientazione del
/// tentativo. Si può andare avanti ([stepForward]), indietro ([stepBack], che
/// gira la mossa al contrario) o saltare a un punto ([goTo]), per esempio
/// all'inizio di un blocco.
///
/// **Tempi.** Come il [Cube3DPresenter], non ha un orologio: chi riproduce a
/// ritmo continuo (la schermata, con un timer) chiede [delayBeforeNext],
/// aspetta quel tempo e chiama [stepForward]. Il ritmo segue gli istanti veri
/// delle mosse, divisi per [speed]; un tempo troppo corto o troppo lungo si
/// porta nei limiti [minDelay] e [maxDelay], così le mosse veloci restano
/// visibili e una pausa di richiamo lunga non ferma la riproduzione.
///
/// Il presenter della vista è dato da chi usa la riproduzione, che può quindi
/// girare la vista con `rotateView`: la rotazione resta mentre le mosse si
/// susseguono.
final class SolveReplay {
  /// Crea la riproduzione di [attempt] sopra [_presenter] e mostra subito il
  /// cubo dopo lo scramble, senza mosse eseguite.
  ///
  /// [startDelay] è l'attesa prima della prima mossa, [minDelay] e [maxDelay]
  /// i limiti dell'attesa tra due mosse, [speed] la velocità (1 è quella
  /// vera, 2 il doppio).
  SolveReplay(
    this._presenter,
    Attempt attempt, {
    this.startDelay = const Duration(milliseconds: 500),
    this.minDelay = const Duration(milliseconds: 150),
    this.maxDelay = const Duration(milliseconds: 1500),
    double speed = 1,
  }) : assert(speed > 0, 'La velocità deve essere positiva'),
       assert(minDelay <= maxDelay, 'Il minimo supera il massimo'),
       _attempt = attempt,
       _moves = attempt.moves,
       _speed = speed,
       _state = attempt.scrambledState {
    goTo(0);
  }

  final Cube3DPresenter _presenter;
  final Attempt _attempt;
  final List<TimedMove> _moves;

  /// L'attesa prima della prima mossa.
  final Duration startDelay;

  /// L'attesa più corta tra due mosse.
  final Duration minDelay;

  /// L'attesa più lunga tra due mosse.
  final Duration maxDelay;

  double _speed;
  int _position = 0;
  CubeState _state;

  /// Quante mosse ha l'esecuzione.
  int get length => _moves.length;

  /// Quante mosse sono state mostrate: da 0 (il cubo dopo lo scramble) a
  /// [length] (il cubo a fine esecuzione).
  int get position => _position;

  /// Vero se non è stata mostrata nessuna mossa.
  bool get isAtStart => _position == 0;

  /// Vero se sono state mostrate tutte le mosse.
  bool get isAtEnd => _position == _moves.length;

  /// Lo stato del cubo mostrato, nella forma del cubo.
  CubeState get state => _state;

  /// La velocità della riproduzione a ritmo continuo: 1 è quella vera.
  double get speed => _speed;

  set speed(double value) {
    assert(value > 0, 'La velocità deve essere positiva');
    _speed = value;
  }

  /// Quanto aspettare prima della mossa successiva, o null se non ce ne sono.
  ///
  /// Prima della prima mossa è [startDelay]. Tra due mosse è il tempo che
  /// l'utente ha lasciato passare, diviso per [speed] e portato tra [minDelay]
  /// e [maxDelay].
  Duration? get delayBeforeNext {
    if (isAtEnd) {
      return null;
    }
    if (isAtStart) {
      return startDelay;
    }
    final gap = _moves[_position].timestamp - _moves[_position - 1].timestamp;
    final scaled = Duration(microseconds: (gap * 1000 / _speed).round());
    if (scaled < minDelay) {
      return minDelay;
    }
    return scaled > maxDelay ? maxDelay : scaled;
  }

  /// Mostra la mossa successiva. Dà falso, senza fare niente, se sono già
  /// state mostrate tutte.
  bool stepForward() {
    if (isAtEnd) {
      return false;
    }
    final move = _moves[_position].move;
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
    final move = _moves[_position - 1].move.inverse;
    _presenter.showCubeMove(move);
    _state = _state.apply(move);
    _position--;
    return true;
  }

  /// Porta la riproduzione dopo [position] mosse, di colpo e senza
  /// animazione; un posto fuori dall'esecuzione si porta all'inizio o alla
  /// fine. Con 0 è il cubo dopo lo scramble.
  void goTo(int position) {
    final target = position < 0
        ? 0
        : (position > _moves.length ? _moves.length : position);
    _state = _attempt.scrambledState.applyAll([
      for (var index = 0; index < target; index++) _moves[index].move,
    ]);
    _position = target;
    _presenter.showState(_state, _attempt.preferences.orientation);
  }
}
