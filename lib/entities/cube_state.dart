/// Stato di un cubo 3x3: dove si trova ogni angolo e ogni spigolo e come è
/// girato.
///
/// I centri non compaiono: il cubo li usa come riferimento per dare il nome
/// alle facce e non si spostano. Posizioni e pezzi hanno lo stesso numero,
/// nell'ordine di Kociemba:
///
/// - angoli (0-7): URF, UFL, ULB, UBR, DFR, DLF, DBL, DRB;
/// - spigoli (0-11): UR, UF, UL, UB, DR, DF, DL, DB, FR, FL, BL, BR.
///
/// `cornerPermutation[i]` è il numero del pezzo che si trova nella posizione
/// `i`; `cornerOrientation[i]` è la rotazione di quel pezzo (0, 1 o 2 terzi di
/// giro). Per gli spigoli vale lo stesso, con orientamento 0 (in posizione)
/// oppure 1 (capovolto). Le quattro liste hanno la stessa forma di quelle
/// dell'evento di stato mandato dal cubo.
///
/// Lo stato non cambia mai dopo la creazione.
final class CubeState {
  const CubeState._({
    required this.cornerPermutation,
    required this.cornerOrientation,
    required this.edgePermutation,
    required this.edgeOrientation,
  });

  /// Crea uno stato dalle quattro liste, copiandole, dopo aver controllato la
  /// loro forma. Lancia [ArgumentError] se la forma non è corretta.
  ///
  /// Il controllo riguarda quanti pezzi ci sono, che nessuno sia ripetuto, che
  /// gli orientamenti siano ammessi e che le loro somme siano corrette. Non
  /// riguarda la parità delle permutazioni: uno stato con soli due angoli
  /// scambiati lo supera, anche se nessuna sequenza di mosse lo produce.
  factory CubeState({
    required List<int> cornerPermutation,
    required List<int> cornerOrientation,
    required List<int> edgePermutation,
    required List<int> edgeOrientation,
  }) {
    _checkPieces(
      label: 'Angoli',
      permutation: cornerPermutation,
      orientation: cornerOrientation,
      count: 8,
      orientations: 3,
    );
    _checkPieces(
      label: 'Spigoli',
      permutation: edgePermutation,
      orientation: edgeOrientation,
      count: 12,
      orientations: 2,
    );
    return CubeState._(
      cornerPermutation: List<int>.unmodifiable(cornerPermutation),
      cornerOrientation: List<int>.unmodifiable(cornerOrientation),
      edgePermutation: List<int>.unmodifiable(edgePermutation),
      edgeOrientation: List<int>.unmodifiable(edgeOrientation),
    );
  }

  /// Il cubo risolto: ogni pezzo al suo posto e senza rotazioni.
  static const solved = CubeState._(
    cornerPermutation: [0, 1, 2, 3, 4, 5, 6, 7],
    cornerOrientation: [0, 0, 0, 0, 0, 0, 0, 0],
    edgePermutation: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  );

  /// Per ogni posizione degli angoli, il numero del pezzo che la occupa.
  final List<int> cornerPermutation;

  /// Per ogni posizione degli angoli, la rotazione del pezzo (0, 1 o 2).
  final List<int> cornerOrientation;

  /// Per ogni posizione degli spigoli, il numero del pezzo che la occupa.
  final List<int> edgePermutation;

  /// Per ogni posizione degli spigoli, l'orientamento del pezzo (0 o 1).
  final List<int> edgeOrientation;

  /// Vero se ogni faccia è di un solo colore. Poiché i centri non si muovono,
  /// coincide con lo stato [solved].
  bool get isSolved => this == solved;

  @override
  bool operator ==(Object other) =>
      other is CubeState &&
      _sameItems(cornerPermutation, other.cornerPermutation) &&
      _sameItems(cornerOrientation, other.cornerOrientation) &&
      _sameItems(edgePermutation, other.edgePermutation) &&
      _sameItems(edgeOrientation, other.edgeOrientation);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(cornerPermutation),
    Object.hashAll(cornerOrientation),
    Object.hashAll(edgePermutation),
    Object.hashAll(edgeOrientation),
  );

  @override
  String toString() =>
      'CubeState(cornerPermutation: $cornerPermutation, '
      'cornerOrientation: $cornerOrientation, '
      'edgePermutation: $edgePermutation, '
      'edgeOrientation: $edgeOrientation)';

  static void _checkPieces({
    required String label,
    required List<int> permutation,
    required List<int> orientation,
    required int count,
    required int orientations,
  }) {
    if (permutation.length != count || orientation.length != count) {
      throw ArgumentError('$label: servono $count valori per lista');
    }
    final distinct = permutation.toSet();
    if (distinct.length != count ||
        distinct.any((piece) => piece < 0 || piece >= count)) {
      throw ArgumentError(
        '$label: i pezzi devono essere i numeri da 0 a ${count - 1}, '
        'ciascuno una volta',
      );
    }
    if (orientation.any((value) => value < 0 || value >= orientations)) {
      throw ArgumentError(
        '$label: gli orientamenti devono stare tra 0 e ${orientations - 1}',
      );
    }
    final total = orientation.fold(0, (sum, value) => sum + value);
    if (total % orientations != 0) {
      throw ArgumentError(
        '$label: la somma degli orientamenti deve essere multipla di '
        '$orientations',
      );
    }
  }
}

bool _sameItems(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
