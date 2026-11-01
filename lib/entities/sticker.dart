import 'package:blindsolveit/entities/move.dart';

/// Uno sticker di un angolo del cubo.
///
/// Un angolo tocca tre facce e porta tre sticker, uno per faccia. Lo sticker
/// si descrive con le tre facce: prima quella su cui sta, poi le altre due in
/// senso orario guardando l'angolo da fuori. Lo sticker U dell'angolo URF è
/// `CornerSticker(Face.up, Face.right, Face.front)`; lo sticker R dello stesso
/// angolo è `CornerSticker(Face.right, Face.front, Face.up)`.
///
/// Gli sticker di angolo sono 24 (8 angoli per 3 facce). Le altre terne di
/// facce non descrivono nessuno sticker (una faccia ripetuta, due facce
/// opposte, le facce di un angolo in senso antiorario) e il costruttore le
/// rifiuta con un [ArgumentError].
///
/// Ogni sticker ha anche un numero d'angolo ([cornerIndex]) e un posto tra i
/// tre dell'angolo ([slot]), con la numerazione che `CubeState` usa per
/// posizioni e pezzi: serve a collegare lo sticker allo stato del cubo.
///
/// Le facce possono essere quelle del cubo (nominate dal centro) o quelle
/// dell'utente (nominate dalla posizione in cui le vede): lo sticker non
/// distingue, lo sa chi lo usa. [mapFaces] passa da un riferimento all'altro.
final class CornerSticker {
  const CornerSticker._(
    this.face,
    this.second,
    this.third,
    this.cornerIndex,
    this.slot,
  );

  /// Crea lo sticker di [face] dell'angolo che ha come altre facce [second] e
  /// [third], in senso orario guardando l'angolo da fuori. Lancia
  /// [ArgumentError] se le tre facce non sono quelle di un angolo in
  /// quell'ordine.
  factory CornerSticker(Face face, Face second, Face third) {
    final found = _locate(face, second, third);
    if (found == null) {
      throw ArgumentError(
        'Non è uno sticker di angolo: '
        '${face.letter}${second.letter}${third.letter}',
      );
    }
    final (cornerIndex, slot) = found;
    return CornerSticker._(face, second, third, cornerIndex, slot);
  }

  /// Crea lo sticker che sta al posto [slot] (0, 1 o 2) dell'angolo numero
  /// [cornerIndex]. Lancia [ArgumentError] se uno dei due numeri è fuori
  /// misura.
  ///
  /// È l'operazione inversa di [cornerIndex] e [slot]. L'angolo 0 è URF, quindi
  /// `CornerSticker.at(0, 1)` è lo sticker R di quell'angolo.
  factory CornerSticker.at(int cornerIndex, int slot) {
    if (cornerIndex < 0 ||
        cornerIndex >= _corners.length ||
        slot < 0 ||
        slot >= 3) {
      throw ArgumentError(
        'Non è uno sticker di angolo: angolo $cornerIndex, posto $slot',
      );
    }
    final (x, y, z) = _corners[cornerIndex];
    return switch (slot) {
      0 => CornerSticker._(x, y, z, cornerIndex, slot),
      1 => CornerSticker._(y, z, x, cornerIndex, slot),
      _ => CornerSticker._(z, x, y, cornerIndex, slot),
    };
  }

  /// Gli otto angoli come terne di facce, nell'ordine di Kociemba (lo stesso
  /// di `CubeState`). In ogni terna le facce sono in senso orario guardando
  /// l'angolo da fuori, a partire da U o D.
  static const _corners = <(Face, Face, Face)>[
    (Face.up, Face.right, Face.front), // URF
    (Face.up, Face.front, Face.left), // UFL
    (Face.up, Face.left, Face.back), // ULB
    (Face.up, Face.back, Face.right), // UBR
    (Face.down, Face.front, Face.right), // DFR
    (Face.down, Face.left, Face.front), // DLF
    (Face.down, Face.back, Face.left), // DBL
    (Face.down, Face.right, Face.back), // DRB
  ];

  /// La faccia su cui sta lo sticker.
  final Face face;

  /// La faccia che segue [face] in senso orario guardando l'angolo da fuori.
  final Face second;

  /// La faccia che segue [second]: l'ultima dell'angolo.
  final Face third;

  /// Il numero dell'angolo a cui appartiene lo sticker (da 0 a 7), nell'ordine
  /// di Kociemba: URF, UFL, ULB, UBR, DFR, DLF, DBL, DRB.
  final int cornerIndex;

  /// Quale dei tre sticker dell'angolo è: 0 per quello su U o D, poi 1 e 2 in
  /// senso orario guardando l'angolo da fuori. Per l'angolo URF sono U (0),
  /// R (1) ed F (2).
  final int slot;

  /// Lo sticker che si ottiene sostituendo ogni faccia con quella data da
  /// [change], per esempio per passare dai nomi delle facce del cubo a quelli
  /// dell'utente.
  ///
  /// Una rotazione del cubo intero conserva il senso orario, quindi il
  /// risultato è sempre uno sticker. Un cambio che non è una rotazione, per
  /// esempio lo scambio delle sole U e D, darebbe facce in senso antiorario:
  /// lancia [ArgumentError].
  CornerSticker mapFaces(Face Function(Face face) change) =>
      CornerSticker(change(face), change(second), change(third));

  /// Il numero dell'angolo e il posto dello sticker che ha queste tre facce,
  /// oppure null se non sono uno sticker di angolo. Ogni terna di [_corners]
  /// vale per il posto 0; con le facce fatte scorrere di un posto vale per il
  /// posto 1, di due per il posto 2.
  static (int, int)? _locate(Face a, Face b, Face c) {
    for (var i = 0; i < _corners.length; i++) {
      final (x, y, z) = _corners[i];
      if ((a, b, c) == (x, y, z)) {
        return (i, 0);
      }
      if ((a, b, c) == (y, z, x)) {
        return (i, 1);
      }
      if ((a, b, c) == (z, x, y)) {
        return (i, 2);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CornerSticker &&
      other.face == face &&
      other.second == second &&
      other.third == third;

  @override
  int get hashCode => Object.hash(face, second, third);

  /// Le lettere delle tre facce, per esempio `ULB`.
  @override
  String toString() => '${face.letter}${second.letter}${third.letter}';
}

/// Uno sticker di uno spigolo del cubo.
///
/// Uno spigolo tocca due facce e porta due sticker. Lo sticker si descrive con
/// le due facce: prima quella su cui sta, poi l'altra. Lo sticker U dello
/// spigolo UF è `EdgeSticker(Face.up, Face.front)`; l'altro sticker dello
/// stesso spigolo, quello F, è `EdgeSticker(Face.front, Face.up)`.
///
/// Gli sticker di spigolo sono 24 (12 spigoli per 2 facce). Le due facce
/// devono essere diverse e non opposte, altrimenti il costruttore lancia un
/// [ArgumentError].
///
/// Come per [CornerSticker], ogni sticker ha un numero di spigolo
/// ([edgeIndex]) e un posto tra i due dello spigolo ([slot]), e le facce
/// possono essere quelle del cubo o quelle dell'utente: [mapFaces] passa da un
/// riferimento all'altro.
final class EdgeSticker {
  const EdgeSticker._(this.face, this.second, this.edgeIndex, this.slot);

  /// Crea lo sticker di [face] dello spigolo che ha come altra faccia
  /// [second]. Lancia [ArgumentError] se le due facce sono la stessa o sono
  /// opposte: nessuno spigolo le tocca insieme.
  factory EdgeSticker(Face face, Face second) {
    final found = _locate(face, second);
    if (found == null) {
      throw ArgumentError(
        'Non è uno sticker di spigolo: ${face.letter}${second.letter}',
      );
    }
    final (edgeIndex, slot) = found;
    return EdgeSticker._(face, second, edgeIndex, slot);
  }

  /// Crea lo sticker che sta al posto [slot] (0 o 1) dello spigolo numero
  /// [edgeIndex]. Lancia [ArgumentError] se uno dei due numeri è fuori
  /// misura.
  ///
  /// È l'operazione inversa di [edgeIndex] e [slot]. Lo spigolo 1 è UF, quindi
  /// `EdgeSticker.at(1, 1)` è lo sticker F di quello spigolo.
  factory EdgeSticker.at(int edgeIndex, int slot) {
    if (edgeIndex < 0 || edgeIndex >= _edges.length || slot < 0 || slot >= 2) {
      throw ArgumentError(
        'Non è uno sticker di spigolo: spigolo $edgeIndex, posto $slot',
      );
    }
    final (x, y) = _edges[edgeIndex];
    return slot == 0
        ? EdgeSticker._(x, y, edgeIndex, slot)
        : EdgeSticker._(y, x, edgeIndex, slot);
  }

  /// I dodici spigoli come coppie di facce, nell'ordine di Kociemba (lo stesso
  /// di `CubeState`). Lo sticker del posto 0 sta sulla prima faccia della
  /// coppia, quello del posto 1 sulla seconda.
  static const _edges = <(Face, Face)>[
    (Face.up, Face.right), // UR
    (Face.up, Face.front), // UF
    (Face.up, Face.left), // UL
    (Face.up, Face.back), // UB
    (Face.down, Face.right), // DR
    (Face.down, Face.front), // DF
    (Face.down, Face.left), // DL
    (Face.down, Face.back), // DB
    (Face.front, Face.right), // FR
    (Face.front, Face.left), // FL
    (Face.back, Face.left), // BL
    (Face.back, Face.right), // BR
  ];

  /// La faccia su cui sta lo sticker.
  final Face face;

  /// L'altra faccia dello spigolo.
  final Face second;

  /// Il numero dello spigolo a cui appartiene lo sticker (da 0 a 11),
  /// nell'ordine di Kociemba: UR, UF, UL, UB, DR, DF, DL, DB, FR, FL, BL, BR.
  final int edgeIndex;

  /// Quale dei due sticker dello spigolo è: 0 per quello sulla prima faccia
  /// del nome dello spigolo, 1 per l'altro. Per lo spigolo UF sono U (0) ed
  /// F (1).
  final int slot;

  /// Lo sticker che si ottiene sostituendo ogni faccia con quella data da
  /// [change], per esempio per passare dai nomi delle facce del cubo a quelli
  /// dell'utente.
  EdgeSticker mapFaces(Face Function(Face face) change) =>
      EdgeSticker(change(face), change(second));

  /// Il numero dello spigolo e il posto dello sticker che ha queste due
  /// facce, oppure null se non sono uno sticker di spigolo.
  static (int, int)? _locate(Face a, Face b) {
    for (var i = 0; i < _edges.length; i++) {
      final (x, y) = _edges[i];
      if ((a, b) == (x, y)) {
        return (i, 0);
      }
      if ((a, b) == (y, x)) {
        return (i, 1);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is EdgeSticker && other.face == face && other.second == second;

  @override
  int get hashCode => Object.hash(face, second);

  /// Le lettere delle due facce, per esempio `UF`.
  @override
  String toString() => '${face.letter}${second.letter}';
}
