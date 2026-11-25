import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Come l'utente tiene il cubo in mano, rispetto al riferimento del cubo.
///
/// Il cubo dà a ogni faccia il nome del suo centro: U è la faccia dal centro
/// bianco, D quella gialla, F la verde, B la blu, R la rossa, L l'arancione
/// (forma del cubo). L'utente scrive invece le mosse secondo ciò che vede: U è
/// la faccia in alto, R quella a destra, F quella davanti, di qualunque colore
/// sia (forma scritta). I due riferimenti coincidono solo se il cubo è tenuto
/// con il bianco in alto e il verde davanti, come nello scramble.
///
/// Un'orientazione è la tabella che dice, per ognuna delle sei posizioni
/// dell'utente, quale faccia del cubo ci si trova. Per tenere distinti i due
/// significati, in questo file un [Face] che indica ciò che l'utente vede si
/// chiama *posizione*, uno che indica il nome del centro si chiama *faccia del
/// cubo*.
///
/// Il verso dei giri non cambia: una posizione e la faccia del cubo che ci sta
/// sono la stessa faccia fisica, quindi un giro orario guardando la faccia da
/// fuori è orario anche per il cubo.
///
/// Le orientazioni possibili sono 24: sei facce possono stare in alto e per
/// ciascuna ce ne sono quattro che possono stare davanti. Si ottengono tutte
/// dallo standard con le rotazioni del cubo intero (x, y, z), ed è così che le
/// trova [all]. Sul cubo vero è stata provata solo `z2` (prototipo #15): con il
/// giallo in alto e il verde davanti, U e D si scambiano, R e L si scambiano,
/// F e B restano.
///
/// Attenzione al nome: `package:flutter/widgets.dart` ha una enum
/// `Orientation` (verticale, orizzontale). Un file che importa tutte e due
/// deve nasconderne una, per esempio con
/// `import 'package:flutter/material.dart' hide Orientation;`.
final class Orientation {
  const Orientation._(this._cubeFaces);

  /// L'orientazione standard: bianco in alto, verde davanti. Ogni posizione ha
  /// la faccia del cubo con il suo stesso nome.
  static const standard = Orientation._([
    Face.up,
    Face.right,
    Face.front,
    Face.down,
    Face.left,
    Face.back,
  ]);

  /// Le 24 orientazioni possibili, in un ordine che non va dato per noto.
  static final List<Orientation> all = List<Orientation>.unmodifiable(
    _shortestRotations.keys,
  );

  /// L'orientazione con la faccia del cubo [top] in alto e [front] davanti.
  ///
  /// Lancia [ArgumentError] se le due facce sono la stessa o sono opposte: in
  /// quel caso nessuna orientazione le ha in alto e davanti.
  factory Orientation.fromTopAndFront({
    required Face top,
    required Face front,
  }) {
    for (final orientation in all) {
      if (orientation.top == top && orientation.front == front) {
        return orientation;
      }
    }
    throw ArgumentError(
      'Alto e davanti devono essere facce adiacenti: '
      '${top.letter} e ${front.letter}',
    );
  }

  /// L'orientazione che si ottiene dallo standard con le [rotations] del cubo
  /// intero, una dopo l'altra nell'ordine dato. Senza rotazioni è lo standard.
  ///
  /// Lo scramble si esegue sempre con il bianco in alto e il verde davanti:
  /// con queste rotazioni l'utente porta poi il cubo nell'orientamento scelto
  /// (la *rotazione di partenza*). [startRotations] fa il percorso inverso.
  factory Orientation.fromRotations(Iterable<RotationMove> rotations) {
    var orientation = standard;
    for (final rotation in rotations) {
      orientation = orientation.rotated(rotation.axis, rotation.turn);
    }
    return orientation;
  }

  /// Per ogni posizione dell'utente, nell'ordine U, R, F, D, L, B (cioè
  /// `Face.values`), la faccia del cubo che ci si trova.
  final List<Face> _cubeFaces;

  /// La faccia del cubo che si trova nella [position] dell'utente: con
  /// `z2` in alto c'è D, quindi `cubeFaceAt(Face.up)` dà `Face.down`. Il giro
  /// di una mossa resta quello.
  Face cubeFaceAt(Face position) => _cubeFaces[position.index];

  /// La posizione dell'utente in cui si trova la [cubeFace]. È l'operazione
  /// inversa di [cubeFaceAt].
  Face positionOf(Face cubeFace) => Face.values[_cubeFaces.indexOf(cubeFace)];

  /// La faccia del cubo che sta in alto.
  Face get top => cubeFaceAt(Face.up);

  /// La faccia del cubo che sta davanti.
  Face get front => cubeFaceAt(Face.front);

  /// Le rotazioni del cubo intero che, partendo dallo standard, portano il cubo
  /// in questa orientazione: la *rotazione di partenza*. Sono le più corte (0,
  /// 1 o 2 rotazioni, e un mezzo giro vale una); con il giallo in alto e il
  /// verde davanti è `z2`. Se due strade hanno la stessa lunghezza vale quella
  /// trovata per prima da [_findShortestRotations].
  ///
  /// La lista non è modificabile. [Orientation.fromRotations] fa il percorso
  /// inverso.
  List<RotationMove> get startRotations => _shortestRotations[this]!;

  /// Le rotazioni del cubo intero che portano questa orientazione in
  /// [target], una dopo l'altra nell'ordine dato: applicate con [rotated] a
  /// questa orientazione danno [target]. Sono le più corte (0, 1 o 2 rotazioni,
  /// e un mezzo giro vale una) e sono nessuna se le due orientazioni sono la
  /// stessa. Se due strade hanno la stessa lunghezza vale quella trovata per
  /// prima, provando gli assi x, y, z e per ognuno il giro orario, il mezzo
  /// giro e l'antiorario.
  ///
  /// Serve a mostrare il cubo che gira da un'orientazione all'altra:
  /// [startRotations] è il caso che parte dallo standard. La lista non è
  /// modificabile.
  List<RotationMove> rotationsTo(Orientation target) {
    final paths = <Orientation, List<RotationMove>>{this: const []};
    final queue = <Orientation>[this];
    for (var i = 0; i < queue.length; i++) {
      final from = queue[i];
      if (from == target) {
        return paths[from]!;
      }
      for (final axis in RotationAxis.values) {
        for (final turn in Turn.values) {
          final next = from.rotated(axis, turn);
          if (!paths.containsKey(next)) {
            paths[next] = List<RotationMove>.unmodifiable([
              ...paths[from]!,
              RotationMove(axis, turn),
            ]);
            queue.add(next);
          }
        }
      }
    }
    throw StateError('Le 24 orientazioni si raggiungono tutte tra loro');
  }

  /// La mossa di faccia che l'utente scrive per la [cubeMove] comunicata dal
  /// cubo, con il cubo tenuto in questa orientazione: la faccia del cubo è
  /// quella che l'utente vede nella posizione data da [positionOf], e il giro
  /// resta lo stesso.
  ///
  /// Non è l'inverso della conversione di `MoveSequence`: il cubo non comunica
  /// le rotazioni, quindi una `D` può essere una `D` o una `Uw`, e qui è letta
  /// sempre come mossa di faccia. Vale se l'utente non gira il cubo dopo la
  /// rotazione di partenza (il giroscopio non è usato).
  FaceMove writtenFor(Move cubeMove) =>
      FaceMove(positionOf(cubeMove.face), cubeMove.turn);

  /// Il contrario di [writtenFor]: la mossa che il cubo comunica per la mossa
  /// di faccia [written], con il cubo tenuto in questa orientazione.
  Move cubeMoveFor(FaceMove written) =>
      Move(cubeFaceAt(written.face), written.turn);

  /// Lo stato del cubo nel riferimento dell'utente: lo stesso cubo, descritto
  /// con i nomi di chi lo tiene in questa orientazione.
  ///
  /// [cubeState] ha posizioni e pezzi nominati dai centri del cubo. Nel
  /// risultato U è la faccia in alto, R quella a destra, F quella davanti, e
  /// ogni pezzo ha il numero che avrebbe nel cubo risolto tenuto così: ogni
  /// colore si chiama come la posizione in cui sta il suo centro. Il cubo
  /// risolto resta quindi lo stato risolto in tutte le 24 orientazioni, e
  /// [CubeState.isSolved] non cambia.
  ///
  /// Sono i nomi della forma scritta, perciò le mosse scritte si applicano
  /// senza tradurle: per ogni [FaceMove] `written`,
  /// `userStateFor(state.apply(cubeMoveFor(written)))` è uguale a
  /// `userStateFor(state).apply(Move(written.face, written.turn))`.
  ///
  /// Per disegnare il cubo come lo vede l'utente, ciò che nel risultato si
  /// chiama `p` va dipinto con il colore del centro [cubeFaceAt] di `p`: con
  /// `z2` la faccia in alto si chiama U ma ha il centro giallo. Dopo una
  /// rotazione del cubo intero basta usare l'orientazione data da [rotated].
  CubeState userStateFor(CubeState cubeState) {
    final cornerPermutation = <int>[];
    final cornerOrientation = <int>[];
    for (var position = 0; position < 8; position++) {
      // Il posto 0 dell'angolo (lo sticker su U o D) nel riferimento
      // dell'utente corrisponde, nel cubo, al posto con le facce date da
      // [cubeFaceAt]. Lo sticker che ci si trova, con i nomi dell'utente, dà
      // il pezzo e la rotazione: se è lo sticker `s` del pezzo, il pezzo è
      // girato di `-s` modulo 3.
      final place = CornerSticker.at(position, 0).mapFaces(cubeFaceAt);
      final sticker = cubeState.cornerStickerAt(place).mapFaces(positionOf);
      cornerPermutation.add(sticker.cornerIndex);
      cornerOrientation.add((3 - sticker.slot) % 3);
    }
    final edgePermutation = <int>[];
    final edgeOrientation = <int>[];
    for (var position = 0; position < 12; position++) {
      // Come per gli angoli. Con due soli sticker per pezzo, `-s` e `s`
      // coincidono modulo 2: la rotazione è il posto dello sticker.
      final place = EdgeSticker.at(position, 0).mapFaces(cubeFaceAt);
      final sticker = cubeState.edgeStickerAt(place).mapFaces(positionOf);
      edgePermutation.add(sticker.edgeIndex);
      edgeOrientation.add(sticker.slot);
    }
    return CubeState(
      cornerPermutation: cornerPermutation,
      cornerOrientation: cornerOrientation,
      edgePermutation: edgePermutation,
      edgeOrientation: edgeOrientation,
    );
  }

  /// L'orientazione dopo che l'utente gira il cubo intero attorno a [axis] di
  /// [turn]: per una `y` si scrive `rotated(RotationAxis.y, Turn.clockwise)`.
  ///
  /// Gli assi sono quelli dell'utente (x verso destra, y verso l'alto, z verso
  /// di lui) e non quelli del cubo, quindi l'ordine delle rotazioni conta: `x`
  /// seguita da `y` dà un'orientazione diversa da `y` seguita da `x`.
  Orientation rotated(RotationAxis axis, Turn turn) {
    final sources = _sources(axis);
    var faces = _cubeFaces;
    for (var i = 0; i < turn.quarters; i++) {
      final before = faces;
      faces = [for (final from in sources) before[from.index]];
    }
    return Orientation._(List<Face>.unmodifiable(faces));
  }

  /// Per un quarto di giro orario del cubo intero attorno a [axis]: da quale
  /// posizione arriva ciò che finisce in ognuna, nell'ordine U, R, F, D, L, B.
  ///
  /// - x gira come R: ciò che stava davanti sale in alto, quello in alto va
  ///   dietro, quello dietro scende, quello in basso va davanti; destra e
  ///   sinistra restano;
  /// - y gira come U: ciò che stava davanti va a sinistra, quello a sinistra
  ///   va dietro, quello dietro va a destra, quello a destra va davanti; alto
  ///   e basso restano;
  /// - z gira come F: ciò che stava in alto va a destra, quello a destra scende,
  ///   quello in basso va a sinistra, quello a sinistra sale; davanti e dietro
  ///   restano.
  static List<Face> _sources(RotationAxis axis) => switch (axis) {
    RotationAxis.x => const [
      Face.front,
      Face.right,
      Face.down,
      Face.back,
      Face.left,
      Face.up,
    ],
    RotationAxis.y => const [
      Face.up,
      Face.back,
      Face.right,
      Face.down,
      Face.front,
      Face.left,
    ],
    RotationAxis.z => const [
      Face.left,
      Face.up,
      Face.front,
      Face.right,
      Face.down,
      Face.back,
    ],
  };

  /// Per ognuna delle 24 orientazioni, le rotazioni più corte che ci portano
  /// dallo standard.
  static final Map<Orientation, List<RotationMove>> _shortestRotations =
      _findShortestRotations();

  /// Cerca per livelli, partendo dallo standard (nessuna rotazione): per ogni
  /// orientazione già trovata prova ogni rotazione (assi x, y, z; per ciascuno
  /// giro orario, mezzo giro e antiorario) e, se arriva a un'orientazione
  /// nuova, tiene quella strada. Le orientazioni escono in ordine di numero di
  /// rotazioni, quindi ogni strada tenuta è una delle più corte.
  static Map<Orientation, List<RotationMove>> _findShortestRotations() {
    final paths = <Orientation, List<RotationMove>>{standard: const []};
    final queue = <Orientation>[standard];
    for (var i = 0; i < queue.length; i++) {
      final from = queue[i];
      for (final axis in RotationAxis.values) {
        for (final turn in Turn.values) {
          final next = from.rotated(axis, turn);
          if (!paths.containsKey(next)) {
            paths[next] = List<RotationMove>.unmodifiable([
              ...paths[from]!,
              RotationMove(axis, turn),
            ]);
            queue.add(next);
          }
        }
      }
    }
    return Map<Orientation, List<RotationMove>>.unmodifiable(paths);
  }

  @override
  bool operator ==(Object other) {
    if (other is! Orientation) return false;
    for (var i = 0; i < _cubeFaces.length; i++) {
      if (_cubeFaces[i] != other._cubeFaces[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_cubeFaces);

  /// La faccia in alto e quella davanti, per esempio
  /// `Orientation(top: D, front: F)`: utile nei messaggi dei test.
  @override
  String toString() =>
      'Orientation(top: ${top.letter}, front: ${front.letter})';
}
