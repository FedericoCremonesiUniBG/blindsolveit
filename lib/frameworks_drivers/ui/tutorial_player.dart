import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:blindsolveit/interface_adapters/presenters/tutorial_replay.dart';

/// Il lettore del tutorial: fa partire e fermare la [TutorialReplay] a ritmo
/// continuo con un timer, e avvisa chi ascolta a ogni cambiamento (il passo,
/// la posizione, la pausa, la velocità).
///
/// Come `ReplayPlayer` per la riproduzione di una solve: la [TutorialReplay]
/// non ha un orologio, e qui, a ogni mossa, si chiede quanto aspettare prima
/// della successiva ([TutorialReplay.delayBeforeNext]) e si aspetta quel
/// tempo. Il giro della mossa lo anima la scena 3D, che ha il suo ticker.
///
/// Ogni comando manuale (una mossa avanti o indietro, un salto, un altro
/// passo) ferma la riproduzione continua. Con [play] a fine passo si riparte
/// dall'inizio del passo. Va chiuso con [dispose], che ferma il timer.
final class TutorialPlayer extends ChangeNotifier {
  /// Crea il lettore sopra [replay].
  TutorialPlayer(this.replay);

  /// Le velocità offerte, dalla più lenta alla più veloce: 1 è la normale.
  static const speeds = [0.5, 1.0, 2.0, 4.0];

  /// Il tutorial che il lettore fa andare. Per leggerne lo stato: i comandi
  /// vanno dati al lettore, che ferma il timer e avvisa chi ascolta.
  final TutorialReplay replay;

  Timer? _timer;
  bool _isPlaying = false;

  /// Vero se la riproduzione corre da sola.
  bool get isPlaying => _isPlaying;

  /// La velocità della riproduzione continua.
  double get speed => replay.speed;

  set speed(double value) {
    replay.speed = value;
    notifyListeners();
  }

  /// Fa partire la riproduzione continua del passo. A fine passo riparte
  /// dall'inizio del passo; senza mosse non fa niente.
  void play() {
    if (_isPlaying || replay.length == 0) {
      return;
    }
    if (replay.isAtEnd) {
      replay.goTo(0);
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
    replay.stepForward();
    notifyListeners();
  }

  /// Ferma la riproduzione e annulla l'ultima mossa mostrata.
  void stepBack() {
    _stop();
    replay.stepBack();
    notifyListeners();
  }

  /// Ferma la riproduzione e porta il passo dopo [position] mosse, di colpo.
  void goTo(int position) {
    _stop();
    replay.goTo(position);
    notifyListeners();
  }

  /// Ferma la riproduzione e porta il cubo all'inizio del passo.
  void restart() => goTo(0);

  /// Ferma la riproduzione e mostra l'inizio del passo successivo.
  void nextStep() {
    _stop();
    replay.nextStep();
    notifyListeners();
  }

  /// Ferma la riproduzione e mostra l'inizio del passo precedente.
  void previousStep() {
    _stop();
    replay.previousStep();
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _isPlaying = false;
  }

  void _schedule() {
    final delay = replay.delayBeforeNext;
    if (delay == null) {
      _isPlaying = false;
      return;
    }
    _timer = Timer(delay, _tick);
  }

  void _tick() {
    _timer = null;
    replay.stepForward();
    _schedule();
    notifyListeners();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
