import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// La scelta dell'orientamento del cubo con due rotelle: una per la faccia che
/// sta in alto e una per quella che sta davanti.
///
/// Le facce sono nominate dal centro del cubo (il bianco è [Face.up], il verde
/// [Face.front] e così via), come in [Orientation]. Le due facce devono essere
/// vicine: se una è in alto, davanti non può stare né la stessa né la sua
/// opposta, e così ogni scelta dà una delle 24 orientazioni, una sola volta.
///
/// **Cosa succede alla rotella davanti quando cambia quella in alto.** La
/// rotella davanti resta ferma: ha sempre quattro voci e non si muove, cambiano
/// solo i colori che le voci mostrano. Se la faccia in alto cambia asse (dal
/// bianco o dal giallo al verde o al blu, per esempio) le facce ammesse
/// davanti sono altre e la voce scelta prende il colore che ha lo stesso posto
/// nel nuovo elenco. Così il risultato dipende solo da dove si ferma la
/// rotella in alto, non dai colori che attraversa mentre gira.
final class OrientationChoice {
  const OrientationChoice._(this.top, this.front);

  /// La scelta che corrisponde a [orientation].
  factory OrientationChoice.of(Orientation orientation) =>
      OrientationChoice._(orientation.top, orientation.front);

  /// Le facce della rotella in alto, nell'ordine in cui compaiono: bianco e
  /// giallo, verde e blu, rosso e arancione. Lo standard (bianco in alto e
  /// verde davanti) è la prima voce di ognuna delle due rotelle.
  static const List<Face> topFaces = [
    Face.up,
    Face.down,
    Face.front,
    Face.back,
    Face.right,
    Face.left,
  ];

  /// Le facce che possono stare davanti quando [top] è in alto, nello stesso
  /// ordine di [topFaces]: tutte tranne [top] e la sua opposta.
  static List<Face> frontFacesFor(Face top) => [
    for (final face in topFaces)
      if (face != top && face != top.opposite) face,
  ];

  /// La faccia del cubo che sta in alto.
  final Face top;

  /// La faccia del cubo che sta davanti.
  final Face front;

  /// Le facce che la rotella davanti offre con questa faccia in alto.
  List<Face> get frontFaces => frontFacesFor(top);

  /// L'orientamento scelto.
  Orientation get orientation =>
      Orientation.fromTopAndFront(top: top, front: front);

  /// La scelta con [newTop] in alto. La rotella davanti resta al suo posto:
  /// se le facce ammesse cambiano, la voce scelta prende quella che ha lo
  /// stesso posto nel nuovo elenco.
  OrientationChoice withTop(Face newTop) => OrientationChoice._(
    newTop,
    frontFacesFor(newTop)[frontFaces.indexOf(front)],
  );

  /// La scelta con [newFront] davanti.
  ///
  /// Lancia [ArgumentError] se [newFront] non è tra le facce ammesse davanti.
  OrientationChoice withFront(Face newFront) {
    if (!frontFaces.contains(newFront)) {
      throw ArgumentError(
        'Davanti non può stare ${newFront.letter} con ${top.letter} in alto',
      );
    }
    return OrientationChoice._(top, newFront);
  }

  @override
  String toString() =>
      'OrientationChoice(top: ${top.letter}, front: ${front.letter})';
}
