import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';

/// Il lettore della riproduzione di una solve: fa partire e fermare la
/// [SolveReplay] a ritmo continuo con un timer, e avvisa chi ascolta a ogni
/// cambiamento (la posizione, la pausa, la velocità).
///
/// La [SolveReplay] non ha un orologio: qui, a ogni mossa, si chiede quanto
/// aspettare prima della successiva ([SolveReplay.delayBeforeNext]) e si
/// aspetta quel tempo. Il giro della mossa lo anima la scena 3D, che ha il
/// suo ticker.
///
/// Ogni comando manuale (una mossa avanti o indietro, un salto, il ritorno
/// all'inizio) ferma la riproduzione continua. Con [play] a fine solve si
/// riparte dall'inizio. Va chiuso con [dispose], che ferma il timer.
final class ReplayPlayer extends ChangeNotifier {
  /// Crea il lettore sopra [_replay].
  ReplayPlayer(this._replay);

  /// Le velocità offerte, dalla più lenta alla più veloce: 1 è quella vera.
  static const speeds = [0.5, 1.0, 2.0, 4.0];

  final SolveReplay _replay;
  Timer? _timer;
  bool _isPlaying = false;

  /// Quante mosse sono state mostrate, da 0 a [length].
  int get position => _replay.position;

  /// Quante mosse ha la solve.
  int get length => _replay.length;

  bool get isAtStart => _replay.isAtStart;

  bool get isAtEnd => _replay.isAtEnd;

  /// Vero se la riproduzione corre da sola.
  bool get isPlaying => _isPlaying;

  /// La velocità della riproduzione continua.
  double get speed => _replay.speed;

  set speed(double value) {
    _replay.speed = value;
    notifyListeners();
  }

  /// Fa partire la riproduzione continua. A fine solve riparte dall'inizio;
  /// senza mosse non fa niente.
  void play() {
    if (_isPlaying || length == 0) {
      return;
    }
    if (isAtEnd) {
      _replay.goTo(0);
    }
    _isPlaying = true;
    _schedule();
    notifyListeners();
  }

  /// Ferma la riproduzione continua, lasciando il cubo dov'è.
  void pause() {
    if (!_isPlaying) {
      return;
    }
    _stop();
    notifyListeners();
  }

  /// Parte se è ferma, si ferma se corre.
  void toggle() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  /// Ferma la riproduzione e mostra la mossa successiva, con il suo giro.
  void stepForward() {
    _stop();
    _replay.stepForward();
    notifyListeners();
  }

  /// Ferma la riproduzione e annulla l'ultima mossa mostrata.
  void stepBack() {
    _stop();
    _replay.stepBack();
    notifyListeners();
  }

  /// Ferma la riproduzione e porta il cubo dopo [position] mosse, di colpo.
  void goTo(int position) {
    _stop();
    _replay.goTo(position);
    notifyListeners();
  }

  /// Ferma la riproduzione e porta il cubo dopo lo scramble.
  void restart() => goTo(0);

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _isPlaying = false;
  }

  void _schedule() {
    final delay = _replay.delayBeforeNext;
    if (delay == null) {
      _isPlaying = false;
      return;
    }
    _timer = Timer(delay, _tick);
  }

  void _tick() {
    _timer = null;
    _replay.stepForward();
    _schedule();
    notifyListeners();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
