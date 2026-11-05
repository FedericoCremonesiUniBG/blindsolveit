import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// Un metodo di risoluzione a occhi chiusi, scritto come dove stanno il buffer
/// e il bersaglio dello scambio, per gli spigoli e per gli angoli.
///
/// Il buffer è il posto da cui si parte: di ogni lettera della memo, lo
/// scambio porta lo sticker che sta nel buffer nel posto della lettera. Il
/// bersaglio è il posto dove l'algoritmo scambia il buffer: il setup porta lì
/// lo sticker della lettera e l'annullamento del setup lo rimette al suo
/// posto.
///
/// Buffer e bersagli sono sticker nei nomi delle facce dell'utente (U è la
/// faccia in alto), non lettere: restano gli stessi anche se l'utente cambia
/// lo schema di lettere. Con lo schema Speffz si leggono come lettere con
/// `LetterScheme` e l'orientazione standard.
final class Method {
  Method({
    required this.name,
    required this.edgeBuffer,
    required this.edgeTarget,
    required this.cornerBuffer,
    required this.cornerTarget,
  });

  /// Old Pochmann: per gli spigoli il buffer è lo sticker U di UR (lettera B
  /// in Speffz) e il bersaglio lo sticker U di UL (D); per gli angoli il
  /// buffer è lo sticker L di LBU (E) e il bersaglio lo sticker D di DFR (V).
  /// Gli spigoli si scambiano con la T-perm, gli angoli con la Y-perm senza la
  /// prima e l'ultima mossa (le regole stanno in `SolutionPlanner`).
  static final oldPochmann = Method(
    name: 'Old Pochmann',
    edgeBuffer: EdgeSticker(Face.up, Face.right),
    edgeTarget: EdgeSticker(Face.up, Face.left),
    cornerBuffer: CornerSticker(Face.left, Face.back, Face.up),
    cornerTarget: CornerSticker(Face.down, Face.front, Face.right),
  );

  /// Il nome del metodo.
  final String name;

  /// Lo sticker di spigolo che fa da buffer.
  final EdgeSticker edgeBuffer;

  /// Lo sticker di spigolo dove l'algoritmo scambia il buffer.
  final EdgeSticker edgeTarget;

  /// Lo sticker di angolo che fa da buffer.
  final CornerSticker cornerBuffer;

  /// Lo sticker di angolo dove l'algoritmo scambia il buffer.
  final CornerSticker cornerTarget;
}
