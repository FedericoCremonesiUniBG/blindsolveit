import 'package:blindsolveit/entities/move.dart';

/// Equivalenza tra sequenze di mosse nella forma del cubo.
///
/// Due mosse su facce opposte (U e D, R e L, F e B) si eseguono in qualunque
/// ordine con lo stesso risultato: `R L'` e `L' R` sono la stessa cosa. Le
/// mosse di fetta (M, E, S) arrivano dal cubo proprio così, come due mosse su
/// facce opposte nell'ordine in cui il cubo le ha rilevate. Anche i giri della
/// stessa faccia si sommano: `R R` è `R2`.
extension MoveEquivalence on Iterable<Move> {
  /// La forma canonica della sequenza, uguale per tutte le sequenze
  /// equivalenti.
  ///
  /// Le mosse consecutive sullo stesso asse formano un gruppo. In un gruppo i
  /// giri di ciascuna faccia si sommano (in quarti di giro, modulo 4) e il
  /// risultato si scrive con la faccia U, R o F per prima e la sua opposta
  /// dopo. Un gruppo che si annulla sparisce, e i gruppi ai suoi lati, se sono
  /// sullo stesso asse, si uniscono: `U R R' U'` diventa la sequenza vuota.
  List<Move> get canonicalForm {
    final groups = <_AxisTurns>[];
    for (final move in this) {
      // U, R e F sono le prime tre facce: ogni asse ha una di queste.
      final first = move.face.index < 3 ? move.face : move.face.opposite;
      if (groups.isEmpty || groups.last.first != first) {
        groups.add(_AxisTurns(first));
      }
      groups.last.add(move);
      if (groups.last.isEmpty) {
        groups.removeLast();
      }
    }
    return [for (final group in groups) ...group.moves];
  }

  /// Vero se le due sequenze hanno la stessa forma canonica.
  ///
  /// Non basta per dire che due sequenze danno lo stesso stato del cubo:
  /// `R U R' U'` ripetuta sei volte lascia il cubo risolto, ma non è
  /// equivalente alla sequenza vuota. Per confrontare gli stati si usa
  /// `CubeState`.
  bool isEquivalentTo(Iterable<Move> other) {
    final a = canonicalForm;
    final b = other.canonicalForm;
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// I giri accumulati su un asse: quelli della faccia [first] (U, R o F) e
/// quelli della sua opposta, in quarti di giro orari modulo 4.
final class _AxisTurns {
  _AxisTurns(this.first);

  final Face first;
  int _firstQuarters = 0;
  int _oppositeQuarters = 0;

  void add(Move move) {
    if (move.face == first) {
      _firstQuarters = (_firstQuarters + move.turn.quarters) % 4;
    } else {
      _oppositeQuarters = (_oppositeQuarters + move.turn.quarters) % 4;
    }
  }

  bool get isEmpty => _firstQuarters == 0 && _oppositeQuarters == 0;

  /// Le mosse del gruppo: prima quella di [first], poi quella dell'opposta.
  List<Move> get moves => [
    if (_firstQuarters != 0) Move(first, _turnOf(_firstQuarters)),
    if (_oppositeQuarters != 0)
      Move(first.opposite, _turnOf(_oppositeQuarters)),
  ];
}

/// Il giro che vale [quarters] quarti di giro orari (da 1 a 3).
Turn _turnOf(int quarters) {
  return Turn.values.singleWhere((turn) => turn.quarters == quarters);
}
