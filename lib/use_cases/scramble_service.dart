import 'dart:isolate';

import 'package:cuber/cuber.dart' show Cube;

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/random_state_generator.dart';

/// Chi trova la soluzione di un cubo scritto come stringa di 54 caratteri
/// nella notazione di Kociemba (le facce U R F D L B, nove sticker ciascuna).
///
/// Risponde con le mosse separate da spazi, per esempio `R U' F2`, oppure
/// `null` se non ne trova una.
typedef FaceletSolver = Future<String?> Function(String facelets);

/// Trova lo scramble di una partita: circa 20 mosse che portano il cubo
/// risolto in uno stato scelto a caso tra tutti quelli possibili.
///
/// Come funziona:
/// 1. [RandomStateGenerator] sceglie uno stato valido a caso;
/// 2. [kociembaFacelets] lo scrive come stringa di 54 caratteri;
/// 3. il solutore di Kociemba (cuber) ne trova la soluzione, cioè le mosse
///    che portano quello stato al cubo risolto. Gira in un isolate, così non
///    blocca la schermata;
/// 4. la soluzione, letta al contrario e con ogni mossa invertita, è lo
///    scramble: applicata al cubo risolto dà proprio lo stato scelto.
///
/// Le mosse dello scramble nominano le facce dal colore del loro centro, come
/// [Move] (U è la faccia con il centro bianco, F quella con il centro verde),
/// quindi vanno eseguite tenendo il cubo con il bianco in alto e il verde
/// davanti.
final class ScrambleService {
  /// Crea il servizio. Senza argomenti sceglie gli stati con un
  /// [RandomStateGenerator] proprio e li risolve con [solveFaceletsInIsolate].
  ///
  /// [generateState] e [solver] si possono dare per le prove: uno stato
  /// fissato, un solutore finto o uno che non usa l'isolate.
  ScrambleService({
    CubeState Function()? generateState,
    this._solver = solveFaceletsInIsolate,
  }) : _generateState = generateState ?? RandomStateGenerator().generate;

  /// Quanti stati si provano al massimo prima di arrendersi.
  ///
  /// Il solutore può non trovare una soluzione (cuber dà `null`): in quel caso
  /// si passa a un altro stato.
  static const maxAttempts = 5;

  final CubeState Function() _generateState;
  final FaceletSolver _solver;

  /// Uno scramble per uno stato scelto a caso.
  ///
  /// Lancia uno [StateError] se il solutore non trova una soluzione in
  /// [maxAttempts] stati, e una [FormatException] se la soluzione non si
  /// legge o contiene mosse che non sono di faccia.
  Future<List<Move>> randomScramble() async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final state = _generateState();
      final solution = await _solver(
        kociembaFacelets(
          cp: state.cornerPermutation,
          co: state.cornerOrientation,
          ep: state.edgePermutation,
          eo: state.edgeOrientation,
        ),
      );
      if (solution != null) {
        return _invert(solution);
      }
    }
    throw StateError('Nessuna soluzione trovata in $maxAttempts stati');
  }

  /// Le mosse di [solution] al contrario, ciascuna invertita.
  static List<Move> _invert(String solution) {
    final inverted = <Move>[];
    for (final written in WrittenMove.parseAll(solution).reversed) {
      if (written is! FaceMove) {
        throw FormatException(
          'La soluzione ha una mossa che non è di faccia: $written',
          solution,
        );
      }
      inverted.add(Move(written.face, written.turn).inverse);
    }
    return inverted;
  }
}

/// Risolve [facelets] con cuber, nell'isolate in cui è chiamata, e dà le mosse
/// separate da spazi (`null` se cuber non trova la soluzione).
String? solveFacelets(String facelets) =>
    Cube.from(facelets).solve()?.toString();

/// Come [solveFacelets], ma in un isolate nuovo, così il calcolo non blocca la
/// schermata. È il solutore predefinito dello [ScrambleService].
///
/// La funzione passata a [Isolate.run] usa solo la stringa e una funzione fuori
/// da ogni classe, così all'isolate arriva soltanto la stringa.
Future<String?> solveFaceletsInIsolate(String facelets) =>
    Isolate.run(() => solveFacelets(facelets));
