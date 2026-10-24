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
/// Le facce possono essere quelle del cubo (nominate dal centro) o quelle
/// dell'utente (nominate dalla posizione in cui le vede): lo sticker non
/// distingue, lo sa chi lo usa. [mapFaces] passa da un riferimento all'altro.
final class CornerSticker {
  const CornerSticker._(this.face, this.second, this.third);

  /// Crea lo sticker di [face] dell'angolo che ha come altre facce [second] e
  /// [third], in senso orario guardando l'angolo da fuori. Lancia
  /// [ArgumentError] se le tre facce non sono quelle di un angolo in
  /// quell'ordine.
  factory CornerSticker(Face face, Face second, Face third) {
    if (!_isCorner(face, second, third)) {
      throw ArgumentError(
        'Non è uno sticker di angolo: '
        '${face.letter}${second.letter}${third.letter}',
      );
    }
    return CornerSticker._(face, second, third);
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

  /// Vero se le tre facce sono, in senso orario, quelle di un angolo, a
  /// partire da una qualunque delle tre: ogni terna di [_corners] vale anche
  /// con le facce fatte scorrere di un posto o di due.
  static bool _isCorner(Face a, Face b, Face c) {
    for (final (x, y, z) in _corners) {
      if ((a, b, c) == (x, y, z) ||
          (a, b, c) == (y, z, x) ||
          (a, b, c) == (z, x, y)) {
        return true;
      }
    }
    return false;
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
/// Come per [CornerSticker], le facce possono essere quelle del cubo o quelle
/// dell'utente, e [mapFaces] passa da un riferimento all'altro.
final class EdgeSticker {
  const EdgeSticker._(this.face, this.second);

  /// Crea lo sticker di [face] dello spigolo che ha come altra faccia
  /// [second]. Lancia [ArgumentError] se le due facce sono la stessa o sono
  /// opposte: nessuno spigolo le tocca insieme.
  factory EdgeSticker(Face face, Face second) {
    if (face == second || face == second.opposite) {
      throw ArgumentError(
        'Non è uno sticker di spigolo: ${face.letter}${second.letter}',
      );
    }
    return EdgeSticker._(face, second);
  }

  /// La faccia su cui sta lo sticker.
  final Face face;

  /// L'altra faccia dello spigolo.
  final Face second;

  /// Lo sticker che si ottiene sostituendo ogni faccia con quella data da
  /// [change], per esempio per passare dai nomi delle facce del cubo a quelli
  /// dell'utente.
  EdgeSticker mapFaces(Face Function(Face face) change) =>
      EdgeSticker(change(face), change(second));

  @override
  bool operator ==(Object other) =>
      other is EdgeSticker && other.face == face && other.second == second;

  @override
  int get hashCode => Object.hash(face, second);

  /// Le lettere delle due facce, per esempio `UF`.
  @override
  String toString() => '${face.letter}${second.letter}';
}
