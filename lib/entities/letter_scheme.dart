import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// Uno schema di lettere per il blindsolving: dà una lettera a ciascuno dei 24
/// sticker di angolo e a ciascuno dei 24 sticker di spigolo. Le lettere
/// servono per memorizzare il cubo e per dire quale pezzo si sta spostando.
///
/// Le lettere sono legate al punto in cui l'utente vede lo sticker, non al suo
/// colore né alla faccia del cubo che lo porta: se l'utente tiene il cubo in
/// un altro modo, ogni sticker cambia lettera. Per questo i metodi prendono
/// anche l'[Orientation], cioè come l'utente tiene il cubo. Gli sticker che
/// entrano ed escono dai metodi sono nei nomi delle facce del cubo (quelli dei
/// centri); i nomi dell'utente restano dentro lo schema. Con l'orientazione
/// standard (bianco in alto, verde davanti) i due riferimenti coincidono.
///
/// Gli angoli e gli spigoli hanno ciascuno le proprie 24 lettere: `C` può
/// essere lo sticker U dell'angolo URF oppure quello U dello spigolo UF,
/// secondo di quale dei due si parla.
///
/// Le lettere dello schema non vanno confuse con la lettera di notazione di
/// una faccia (`Face.letter`: U, R, F, D, L, B).
final class LetterScheme {
  LetterScheme._({
    required this.name,
    required List<String> letters,
    required List<CornerSticker> corners,
    required List<EdgeSticker> edges,
  }) : letters = List<String>.unmodifiable(letters),
       _corners = List<CornerSticker>.unmodifiable(corners),
       _edges = List<EdgeSticker>.unmodifiable(edges);

  /// Speffz, proposto da Ville Seppänen e Rob Holt nel 2010.
  ///
  /// Per ogni faccia, nell'ordine U, L, F, R, B, D, ci sono quattro lettere
  /// per gli angoli e quattro per gli spigoli, a partire dal punto in alto a
  /// sinistra e in senso orario, guardando la faccia da fuori con U in alto
  /// (per la faccia U con B in alto, per la faccia D con F in alto). Le lettere
  /// da A a D stanno quindi su U, da E a H su L, da I a L su F, da M a P su R,
  /// da Q a T su B e da U a X su D. Sulla faccia U, per esempio, gli angoli
  /// sono A (ULB), B (UBR), C (URF) e D (UFL), e gli spigoli A (UB), B (UR),
  /// C (UF) e D (UL).
  ///
  /// Le tabelle sono scritte con i nomi delle facce dell'utente, nell'ordine
  /// alfabetico delle lettere.
  static final speffz = LetterScheme._(
    name: 'Speffz',
    letters: 'ABCDEFGHIJKLMNOPQRSTUVWX'.split(''),
    corners: [
      // Faccia U
      CornerSticker(Face.up, Face.left, Face.back), // A
      CornerSticker(Face.up, Face.back, Face.right), // B
      CornerSticker(Face.up, Face.right, Face.front), // C
      CornerSticker(Face.up, Face.front, Face.left), // D
      // Faccia L
      CornerSticker(Face.left, Face.back, Face.up), // E
      CornerSticker(Face.left, Face.up, Face.front), // F
      CornerSticker(Face.left, Face.front, Face.down), // G
      CornerSticker(Face.left, Face.down, Face.back), // H
      // Faccia F
      CornerSticker(Face.front, Face.left, Face.up), // I
      CornerSticker(Face.front, Face.up, Face.right), // J
      CornerSticker(Face.front, Face.right, Face.down), // K
      CornerSticker(Face.front, Face.down, Face.left), // L
      // Faccia R
      CornerSticker(Face.right, Face.front, Face.up), // M
      CornerSticker(Face.right, Face.up, Face.back), // N
      CornerSticker(Face.right, Face.back, Face.down), // O
      CornerSticker(Face.right, Face.down, Face.front), // P
      // Faccia B
      CornerSticker(Face.back, Face.right, Face.up), // Q
      CornerSticker(Face.back, Face.up, Face.left), // R
      CornerSticker(Face.back, Face.left, Face.down), // S
      CornerSticker(Face.back, Face.down, Face.right), // T
      // Faccia D
      CornerSticker(Face.down, Face.left, Face.front), // U
      CornerSticker(Face.down, Face.front, Face.right), // V
      CornerSticker(Face.down, Face.right, Face.back), // W
      CornerSticker(Face.down, Face.back, Face.left), // X
    ],
    edges: [
      // Faccia U
      EdgeSticker(Face.up, Face.back), // A
      EdgeSticker(Face.up, Face.right), // B
      EdgeSticker(Face.up, Face.front), // C
      EdgeSticker(Face.up, Face.left), // D
      // Faccia L
      EdgeSticker(Face.left, Face.up), // E
      EdgeSticker(Face.left, Face.front), // F
      EdgeSticker(Face.left, Face.down), // G
      EdgeSticker(Face.left, Face.back), // H
      // Faccia F
      EdgeSticker(Face.front, Face.up), // I
      EdgeSticker(Face.front, Face.right), // J
      EdgeSticker(Face.front, Face.down), // K
      EdgeSticker(Face.front, Face.left), // L
      // Faccia R
      EdgeSticker(Face.right, Face.up), // M
      EdgeSticker(Face.right, Face.back), // N
      EdgeSticker(Face.right, Face.down), // O
      EdgeSticker(Face.right, Face.front), // P
      // Faccia B
      EdgeSticker(Face.back, Face.up), // Q
      EdgeSticker(Face.back, Face.left), // R
      EdgeSticker(Face.back, Face.down), // S
      EdgeSticker(Face.back, Face.right), // T
      // Faccia D
      EdgeSticker(Face.down, Face.front), // U
      EdgeSticker(Face.down, Face.right), // V
      EdgeSticker(Face.down, Face.back), // W
      EdgeSticker(Face.down, Face.left), // X
    ],
  );

  /// Il nome dello schema.
  final String name;

  /// Le lettere dello schema, nell'ordine in cui sono assegnate.
  final List<String> letters;

  /// Gli sticker di angolo nei nomi dell'utente: quello di `letters[i]` è
  /// `_corners[i]`.
  final List<CornerSticker> _corners;

  /// Gli sticker di spigolo nei nomi dell'utente: quello di `letters[i]` è
  /// `_edges[i]`.
  final List<EdgeSticker> _edges;

  /// La lettera dello [sticker] di angolo, dato nei nomi delle facce del cubo,
  /// per un utente che tiene il cubo come dice [orientation].
  String letterOfCorner(CornerSticker sticker, Orientation orientation) {
    final seen = sticker.mapFaces(orientation.positionOf);
    return letters[_corners.indexOf(seen)];
  }

  /// Lo sticker di angolo che ha [letter], nei nomi delle facce del cubo, per
  /// un utente che tiene il cubo come dice [orientation]. Lancia
  /// [ArgumentError] se la lettera non è nello schema.
  CornerSticker cornerWithLetter(String letter, Orientation orientation) {
    final seen = _corners[_indexOf(letter)];
    return seen.mapFaces(orientation.cubeFaceAt);
  }

  /// La lettera dello [sticker] di spigolo, dato nei nomi delle facce del
  /// cubo, per un utente che tiene il cubo come dice [orientation].
  String letterOfEdge(EdgeSticker sticker, Orientation orientation) {
    final seen = sticker.mapFaces(orientation.positionOf);
    return letters[_edges.indexOf(seen)];
  }

  /// Lo sticker di spigolo che ha [letter], nei nomi delle facce del cubo, per
  /// un utente che tiene il cubo come dice [orientation]. Lancia
  /// [ArgumentError] se la lettera non è nello schema.
  EdgeSticker edgeWithLetter(String letter, Orientation orientation) {
    final seen = _edges[_indexOf(letter)];
    return seen.mapFaces(orientation.cubeFaceAt);
  }

  /// Il posto della [letter] nell'elenco delle lettere (le tabelle hanno lo
  /// stesso ordine). Lancia [ArgumentError] se la lettera non c'è.
  int _indexOf(String letter) {
    final index = letters.indexOf(letter);
    if (index < 0) {
      throw ArgumentError('Lettera non presente nello schema $name: "$letter"');
    }
    return index;
  }
}
