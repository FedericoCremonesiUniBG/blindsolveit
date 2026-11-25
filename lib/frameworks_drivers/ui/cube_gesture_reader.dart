import 'dart:math' as math;
import 'dart:ui';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Traduce i gesti delle dita sul cubo in rotazioni della vista.
///
/// Un gesto vale un quarto di giro e basta, anche se le dita continuano a
/// muoversi: la prima volta che superano la soglia danno la rotazione, e fino
/// a quando tutte le dita non si sollevano non ne danno altre.
///
/// - **Scorrimento con un dito**: dà la rotazione dell'asse in cui il dito si è
///   spostato di più, nel verso in cui il cubo seguirebbe il dito. In
///   orizzontale `y` (verso sinistra) o `y'` (verso destra), in verticale `x`
///   (verso l'alto) o `x'` (verso il basso). La faccia davanti va dove va il
///   dito.
/// - **Torsione con due dita**: dà `z` se le dita girano in senso orario sullo
///   schermo, `z'` se in senso antiorario. Con due dita lo spostamento non
///   conta, solo la torsione. Se nel gesto sono comparse due dita, uno
///   scorrimento con un dito solo non conta più: un'altra torsione non
///   riuscita non deve girare il cubo di lato.
///
/// Non conosce i widget e non usa i riconoscitori di Flutter: riceve gli
/// eventi grezzi di ogni dito (arriva, si muove, si solleva) e fa i conti da
/// sé. La torsione è la somma dei piccoli cambi di angolo della retta tra le
/// prime due dita, ognuno riportato tra meno e più pi greco, quindi non ha
/// salti quando la retta passa per l'orizzontale. Si prova senza schermo. La
/// classe [CubeTouchRotation] la collega ai gesti veri.
final class CubeGestureReader {
  CubeGestureReader({this.swipeDistance = 24, this.twistAngle = 0.3})
    : assert(swipeDistance > 0),
      assert(twistAngle > 0);

  /// Di quanto deve spostarsi il dito, in pixel logici, perché lo scorrimento
  /// conti. Un po' più della tolleranza con cui un tocco si distingue da uno
  /// scorrimento, perché un tocco incerto non giri il cubo.
  final double swipeDistance;

  /// Di quanto devono girare le due dita, in radianti, perché la torsione
  /// conti (0,3 sono circa 17 gradi).
  final double twistAngle;

  /// Le dita appoggiate, con l'ultimo punto noto, nell'ordine in cui sono
  /// arrivate.
  final Map<int, Offset> _fingers = {};

  /// Vero se il gesto in corso ha già dato la sua rotazione.
  bool _done = false;

  /// Vero se nel gesto in corso ci sono state due dita insieme.
  bool _hadTwoFingers = false;

  /// Dove stava il centro delle dita quando è arrivato l'ultimo dito, o quando
  /// ne è stato sollevato uno.
  Offset _origin = Offset.zero;

  /// L'angolo della retta tra le prime due dita all'ultima notizia.
  double _lastAngle = 0;

  /// Di quanto hanno girato le due dita da quando sono due (o da quando è
  /// cambiata la coppia), in radianti, positivo in senso orario.
  double _twisted = 0;

  /// Vero se il gesto in corso ha già dato la sua rotazione.
  bool get isDone => _done;

  /// Quante dita sono appoggiate adesso.
  int get fingerCount => _fingers.length;

  /// Il dito [pointer] si appoggia in [position]. Se è il primo, comincia un
  /// gesto nuovo.
  void down(int pointer, Offset position) {
    if (_fingers.isEmpty) {
      _done = false;
      _hadTwoFingers = false;
    }
    _fingers[pointer] = position;
    if (_fingers.length >= 2) _hadTwoFingers = true;
    _restart();
  }

  /// Il dito [pointer] si sposta in [position].
  ///
  /// Dà la rotazione da fare, una sola volta per gesto, oppure `null`. Un dito
  /// che non è appoggiato non conta.
  RotationMove? move(int pointer, Offset position) {
    if (!_fingers.containsKey(pointer)) return null;
    _fingers[pointer] = position;
    if (_done) return null;
    final RotationMove? result;
    if (_fingers.length >= 2) {
      result = _twist();
    } else if (_hadTwoFingers) {
      result = null;
    } else {
      result = _swipe(_center - _origin);
    }
    if (result != null) _done = true;
    return result;
  }

  /// Il dito [pointer] si solleva (o il sistema annulla il suo tocco). Con
  /// l'ultimo dito il gesto finisce.
  void up(int pointer) {
    if (_fingers.remove(pointer) == null) return;
    _restart();
  }

  /// Da qui si misurano lo spostamento e la torsione: il numero o la coppia
  /// di dita è cambiato.
  void _restart() {
    _origin = _center;
    _lastAngle = _lineAngle;
    _twisted = 0;
  }

  /// Il centro delle dita appoggiate.
  Offset get _center {
    if (_fingers.isEmpty) return Offset.zero;
    var sum = Offset.zero;
    for (final position in _fingers.values) {
      sum += position;
    }
    return sum / _fingers.length.toDouble();
  }

  /// L'angolo, in radianti, della retta dalla prima alla seconda delle dita
  /// appoggiate: cresce quando la seconda gira in senso orario sullo
  /// schermo. Zero se le dita non sono due.
  double get _lineAngle {
    if (_fingers.length < 2) return 0;
    final positions = _fingers.values.toList();
    final line = positions[1] - positions[0];
    return math.atan2(line.dy, line.dx);
  }

  /// La rotazione di una torsione, se è arrivata alla soglia.
  RotationMove? _twist() {
    final angle = _lineAngle;
    final step = angle - _lastAngle;
    _lastAngle = angle;
    // Il cambio tra due notizie è piccolo, ma la differenza può uscire da
    // meno e più pi greco se la retta passa per l'orizzontale: si riporta.
    _twisted += math.atan2(math.sin(step), math.cos(step));
    if (_twisted.abs() < twistAngle) return null;
    return RotationMove(
      RotationAxis.z,
      _twisted > 0 ? Turn.clockwise : Turn.counterclockwise,
    );
  }

  /// La rotazione di uno scorrimento di [delta], se basta. Prevale l'asse in
  /// cui il dito si è spostato di più; a parità l'orizzontale.
  RotationMove? _swipe(Offset delta) {
    if (math.max(delta.dx.abs(), delta.dy.abs()) < swipeDistance) return null;
    if (delta.dx.abs() >= delta.dy.abs()) {
      // Il dito va a destra: la faccia davanti va a destra, come y'.
      return RotationMove(
        RotationAxis.y,
        delta.dx > 0 ? Turn.counterclockwise : Turn.clockwise,
      );
    }
    // Il dito va in su (dy negativo): la faccia davanti va in alto, come x.
    return RotationMove(
      RotationAxis.x,
      delta.dy < 0 ? Turn.clockwise : Turn.counterclockwise,
    );
  }
}
