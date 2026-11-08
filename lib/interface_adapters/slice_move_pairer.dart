import 'dart:async';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/paired_move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Riunisce le mosse del cubo che formano una mossa dello strato centrale.
///
/// Il cubo comunica solo mosse di faccia: una `M`, una `E` o una `S` arriva
/// come due mosse di facce opposte con versi opposti, in qualunque ordine, a
/// pochi millisecondi l'una dall'altra e spesso in due notifiche diverse
/// (prototipo `#13`). Questa classe ascolta le mosse di `ICubeConnection.moves`
/// e consegna su [moves] una [CubeSliceMove] per ogni coppia riconosciuta e una
/// [SingleMove] per ogni mossa che non ha trovato la compagna. Non cambia le
/// mosse di `ICubeConnection`: i confronti usano la forma del cubo e
/// l'equivalenza su facce opposte, e non ne hanno bisogno.
///
/// **La regola.** Due mosse consecutive formano una mossa dello strato
/// centrale se sono su facce opposte, una in senso orario e l'altra in senso
/// antiorario, e se tra i loro istanti passano al massimo [window]
/// millisecondi (40 per impostazione). Le coppie sono `{R, L'}` per `M`,
/// `{R', L}` per `M'`, `{U, D'}` per `E`, `{U', D}` per `E'`, `{F', B}` per `S`
/// e `{F, B'}` per `S'`. Una mossa appartiene a una sola coppia, e una coppia
/// si forma con la mossa che segue subito. Un mezzo giro dello strato
/// centrale arriva come quattro quarti di giro e dà due mosse uguali una dopo
/// l'altra (`M2` sono due `M'`): il cubo non distingue `M2` da `M M`.
///
/// **L'attesa.** Una coppia può essere divisa in due notifiche, quindi la
/// prima mossa non si consegna subito: aspetta la successiva per [window]. Se
/// la successiva arriva prima, si decide subito: le due mosse si consegnano
/// come coppia, oppure la prima da sola e la seconda passa in attesa a sua
/// volta. Se non arriva niente, la prima si consegna da sola alla fine
/// dell'attesa. Ogni mossa arriva a chi ascolta [moves] con un ritardo fino a
/// [window], che non incide sugli istanti: quelli restano della mossa.
///
/// Una seconda mossa che arriva dopo la fine dell'attesa non si accoppia più
/// con la prima, già consegnata, anche se i loro istanti distano meno di
/// [window].
///
/// Gli istanti sono quelli di `TimedMove`: sull'orologio del cubo, con la
/// correzione di `CubeClockWindow`. La regola dei 40 ms è stata approvata sul
/// prototipo `#13` e va confermata su solve vere (F9).
class SliceMovePairer {
  /// Crea l'accoppiatore e si mette in ascolto di [source]. [window] è
  /// l'intervallo massimo tra gli istanti delle due mosse di una coppia e,
  /// insieme, l'attesa della seconda mossa; deve essere positivo.
  SliceMovePairer(
    Stream<TimedMove> source, {
    this.window = const Duration(milliseconds: 40),
  }) : assert(window > Duration.zero) {
    _subscription = source.listen(
      _onMove,
      onError: _output.addError,
      onDone: _onDone,
    );
  }

  /// L'intervallo massimo tra le due mosse di una coppia e l'attesa della
  /// seconda.
  final Duration window;

  final StreamController<PairedMove> _output =
      StreamController<PairedMove>.broadcast();
  late final StreamSubscription<TimedMove> _subscription;

  /// La mossa che aspetta la compagna, con il timer della sua attesa.
  TimedMove? _held;
  Timer? _timer;

  /// Le mosse accoppiate, nell'ordine in cui le ha eseguite l'utente. Flusso
  /// broadcast; si chiude quando si chiude il flusso di partenza.
  Stream<PairedMove> get moves => _output.stream;

  /// Smette di ascoltare e chiude [moves]. Una mossa ancora in attesa non
  /// viene consegnata.
  Future<void> dispose() async {
    _cancelTimer();
    _held = null;
    await _subscription.cancel();
    await _output.close();
  }

  void _onMove(TimedMove move) {
    final held = _held;
    if (held == null) {
      _hold(move);
      return;
    }
    _cancelTimer();
    final pair = _pair(held, move);
    if (pair != null) {
      _held = null;
      _emit(pair);
    } else {
      _emit(SingleMove(held.move, held.timestamp));
      _hold(move);
    }
  }

  /// Mette [move] in attesa della compagna.
  void _hold(TimedMove move) {
    _held = move;
    _timer = Timer(window, _release);
  }

  /// L'attesa è finita senza una compagna: la mossa si consegna da sola.
  void _release() {
    final held = _held;
    _timer = null;
    _held = null;
    if (held != null) {
      _emit(SingleMove(held.move, held.timestamp));
    }
  }

  /// Il flusso di partenza è finito: la mossa in attesa non avrà compagna.
  void _onDone() {
    _cancelTimer();
    _release();
    unawaited(_output.close());
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _emit(PairedMove move) {
    if (!_output.isClosed) {
      _output.add(move);
    }
  }

  /// La mossa dello strato centrale che [first] e [second] formano, o `null`
  /// se non formano una coppia.
  CubeSliceMove? _pair(TimedMove first, TimedMove second) {
    final a = first.move;
    final b = second.move;
    final oppositeFaces = a.face.opposite == b.face;
    final oppositeQuarters = a.turn != Turn.half && b.turn == a.turn.inverse;
    final interval = second.timestamp - first.timestamp;
    if (!oppositeFaces || !oppositeQuarters || interval > _windowMs) {
      return null;
    }
    // Il giro della mossa dello strato centrale è quello della faccia di
    // riferimento: R per M, U per E, B per S. L'altra gira al contrario.
    final (slice, reference) = switch (a.face) {
      Face.right || Face.left => (Slice.middle, Face.right),
      Face.up || Face.down => (Slice.equator, Face.up),
      Face.front || Face.back => (Slice.standing, Face.back),
    };
    final turn = a.face == reference ? a.turn : b.turn;
    return CubeSliceMove(slice, turn, a, b, first.timestamp);
  }

  int get _windowMs => window.inMilliseconds;
}
