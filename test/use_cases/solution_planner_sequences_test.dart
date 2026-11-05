import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

// Le sequenze delle lettere nella forma del cubo (card #45): setup, algoritmo
// e annullamento del setup, convertiti insieme da MoveSequence con la partenza
// data dall'orientazione dell'utente.
//
// I valori attesi vengono da un modello indipendente in Python: gli sticker di
// un cubo fisico in 3D, tenuto in ognuna delle 24 orientazioni, su cui la
// sequenza scritta si esegue con rotazioni vere degli strati, comprese le
// wide, quelle dello strato centrale e le rotazioni. Lo stesso modello ha
// controllato, per ogni lettera e per ogni orientazione, che la forma del
// cubo dia lo stesso risultato della sequenza scritta. Gli effetti degli
// algoritmi sono scritti come "posto=sticker", come in
// default_setup_moves_test.dart.

/// Dopo la T-perm: gli angoli URF e UBR si scambiano senza girarsi. Succede
/// a ogni T-perm, e a ogni scorciatoia che la sostituisce, qualunque sia il
/// setup.
const _tPermCorners = 'URF=UBR RFU=BRU FUR=RUB UBR=URF BRU=RFU RUB=FUR';

/// Dopo la Y-perm senza la prima e l'ultima mossa: gli spigoli UB e UL si
/// scambiano senza capovolgersi. Succede a ogni Y-perm ridotta, e alla
/// parità, qualunque sia il setup.
const _yPermEdges = 'UB=UL BU=LU UL=UB LU=BU';

/// Uno scramble di 12 mosse che non capovolge spigoli (solo F2 e B2).
const _flatScrambleA = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// Un altro scramble di 12 mosse che non capovolge spigoli.
const _flatScrambleB = "D2 L U2 R' B2 D L2 F2 U' R2 D' L'";

/// Il pianificatore con lo schema Speffz, per un utente che tiene il cubo come
/// dice [held].
SolutionPlanner _planner([Orientation held = Orientation.standard]) {
  return SolutionPlanner(scheme: LetterScheme.speffz, orientation: held);
}

/// L'orientazione con la faccia del cubo [top] in alto e [front] davanti.
Orientation _held(Face top, Face front) {
  return Orientation.fromTopAndFront(top: top, front: front);
}

/// Le mosse della forma del cubo di [sequence], separate da spazi.
String _cubeMoves(MoveSequence sequence) => sequence.cubeMoves.join(' ');

/// Legge gli sticker cambiati scritti come "posto=sticker", separati da
/// spazi.
Map<String, String> _changes(String text) {
  final changes = <String, String>{};
  for (final pair in text.split(' ')) {
    final [place, sticker] = pair.split('=');
    changes[place] = sticker;
  }
  return changes;
}

/// Lo sticker di spigolo che sta sull'altra faccia dello stesso spigolo: da
/// `UR` a `RU`.
String _otherEdgeSticker(String name) => name[1] + name[0];

/// Lo sticker di angolo che segue in senso orario quello dello stesso angolo:
/// da `URF` a `RFU`.
String _nextCornerSticker(String name) => name.substring(1) + name[0];

/// Il secondo sticker dello stesso angolo in senso orario: da `URF` a `FUR`.
String _lastCornerSticker(String name) {
  return name.substring(2) + name.substring(0, 2);
}

/// Cosa cambia quando lo spigolo [place] si scambia con il buffer: i due
/// sticker si scambiano e, con loro, quelli sull'altra faccia dello stesso
/// spigolo.
Map<String, String> _edgeSwap(String buffer, String place) => {
  buffer: place,
  place: buffer,
  _otherEdgeSticker(buffer): _otherEdgeSticker(place),
  _otherEdgeSticker(place): _otherEdgeSticker(buffer),
};

/// Cosa cambia quando l'angolo [place] si scambia con il buffer: i due sticker
/// si scambiano e, con loro, il secondo e il terzo in senso orario.
Map<String, String> _cornerSwap(String buffer, String place) => {
  buffer: place,
  place: buffer,
  _nextCornerSticker(buffer): _nextCornerSticker(place),
  _nextCornerSticker(place): _nextCornerSticker(buffer),
  _lastCornerSticker(buffer): _lastCornerSticker(place),
  _lastCornerSticker(place): _lastCornerSticker(buffer),
};

/// Gli sticker di spigolo che non sono nel loro posto: da "posto" a "sticker".
Map<String, String> _changedEdges(CubeState state) {
  final changed = <String, String>{};
  for (final name in edgeStickerNames) {
    final sticker = '${state.edgeStickerAt(edgeSticker(name))}';
    if (sticker != name) {
      changed[name] = sticker;
    }
  }
  return changed;
}

/// Gli sticker di angolo che non sono nel loro posto: da "posto" a "sticker".
Map<String, String> _changedCorners(CubeState state) {
  final changed = <String, String>{};
  for (final name in cornerStickerNames) {
    final sticker = '${state.cornerStickerAt(cornerSticker(name))}';
    if (sticker != name) {
      changed[name] = sticker;
    }
  }
  return changed;
}

/// La faccia con la lettera di notazione [letter].
Face _face(String letter) {
  return Face.values.firstWhere((face) => face.letter == letter);
}

/// Un posto o uno sticker scritto con le facce che vede l'utente (`UR`),
/// riscritto con le facce del cubo tenuto in [held]: ogni faccia diventa
/// quella del cubo che sta in quella posizione.
String _inCubeFaces(String name, Orientation held) {
  final faces = [for (final letter in name.split('')) _face(letter)];
  return faces.map((face) => held.cubeFaceAt(face).letter).join();
}

/// Come [_inCubeFaces], per tutti i posti e gli sticker di [changes].
Map<String, String> _relabeled(Map<String, String> changes, Orientation held) {
  return {
    for (final MapEntry(:key, :value) in changes.entries)
      _inCubeFaces(key, held): _inCubeFaces(value, held),
  };
}

void main() {
  final scheme = LetterScheme.speffz;
  final method = Method.oldPochmann;
  final manager = SetupMovesManager();
  final edgeBuffer = '${method.edgeBuffer}';
  final cornerBuffer = '${method.cornerBuffer}';

  // Come tiene il cubo l'utente, oltre allo standard (bianco in alto, verde
  // davanti): giallo in alto, rosso in alto e verde in alto con il giallo
  // davanti.
  final yellowTop = _held(Face.down, Face.front);
  final redTop = _held(Face.right, Face.front);
  final greenTop = _held(Face.front, Face.down);

  // Le lettere con un setup: tutte tranne gli sticker del buffer.
  final edgeLetters = [
    for (final letter in scheme.letters)
      if (manager.edgeSetup(letter) != null) letter,
  ];
  final cornerLetters = [
    for (final letter in scheme.letters)
      if (manager.cornerSetup(letter) != null) letter,
  ];

  // Il posto della lettera nei nomi delle facce dell'utente.
  String edgePlace(String letter) {
    return '${scheme.edgeWithLetter(letter, Orientation.standard)}';
  }

  String cornerPlace(String letter) {
    return '${scheme.cornerWithLetter(letter, Orientation.standard)}';
  }

  group('esempi', () {
    test('lettera A degli spigoli, cubo tenuto in modo standard', () {
      final sequence = _planner().edgeSequence('A');

      expect(
        '$sequence',
        "Lw2 D' L2 R U R' U' R' F R2 U' R' U' R U R' F' L2 D Lw2",
      );
      expect(
        _cubeMoves(sequence),
        "R2 U' L2 R D R' D' R' B R2 D' R' D' R D R' B' L2 U R2",
      );
    });

    test('lettera E degli spigoli, cubo tenuto in modo standard', () {
      final sequence = _planner().edgeSequence('E');

      expect(
        '$sequence',
        "L Dw' L R U R' U' R' F R2 U' R' U' R U R' F' L' Dw L'",
      );
      expect(
        _cubeMoves(sequence),
        "L U' F B U B' U' B' R B2 U' B' U' B U B' R' F' U L'",
      );
    });

    test('lettera E degli spigoli, giallo in alto', () {
      final sequence = _planner(yellowTop).edgeSequence('E');

      expect(
        _cubeMoves(sequence),
        "R D' F B D B' D' B' L B2 D' B' D' B D B' L' F' D R'",
      );
    });

    test('lettera O degli spigoli, rosso in alto', () {
      final sequence = _planner(redTop).edgeSequence('O');

      expect(
        '$sequence',
        "D2 L' Dw' L R U R' U' R' F R2 U' R' U' R U R' F' L' Dw L D2",
      );
      expect(
        _cubeMoves(sequence),
        "L2 U' R' F B R B' R' B' D B2 R' B' R' B R B' D' F' R U L2",
      );
    });

    test("lettera I degli angoli, rosso in alto: R' R non si semplifica", () {
      final sequence = _planner(redTop).cornerSequence('I');

      expect('$sequence', "F R' R U' R' U' R U R' F' R U R' U' R' F R R F'");
      expect(
        _cubeMoves(sequence),
        "F D' D R' D' R' D R D' F' D R D' R' D' F D D F'",
      );
    });

    test('lettera S degli angoli, giallo in alto', () {
      final sequence = _planner(yellowTop).cornerSequence('S');

      expect('$sequence', "D F' R U' R' U' R U R' F' R U R' U' R' F R F D'");
      expect(
        _cubeMoves(sequence),
        "U F' L D' L' D' L D L' F' L D L' D' L' F L F U'",
      );
    });

    test('la Ja con x e r (lettera A), standard e verde in alto', () {
      final standard = _planner().edgeShortcutSequences('A').first;
      final green = _planner(greenTop).edgeShortcutSequences('A').first;

      expect('$standard', "x R2 F R F' R U2 Rw' U Rw U2 x'");
      expect(_cubeMoves(standard), "R2 D R D' R F2 L' U L F2");
      expect(_cubeMoves(green), "R2 B R B' R D2 L' F L D2");
    });

    test('la seconda Ja (lettera A), giallo in alto', () {
      final sequences = _planner(yellowTop).edgeShortcutSequences('A');

      expect('${sequences.last}', "U' R' U L' U2 R U' R' U2 R L");
      expect(_cubeMoves(sequences.last), "D' L' D R' D2 L D' L' D2 L R");
    });

    test('la Jb (lettera C), rosso in alto', () {
      final sequences = _planner(redTop).edgeShortcutSequences('C');

      expect(
        _cubeMoves(sequences.single),
        "D R D' F' D R D' R' D' F D2 R' D' R'",
      );
    });

    test('le due Ra della parità, giallo in alto e rosso in alto', () {
      final yellow = _planner(yellowTop).paritySequences();
      final red = _planner(redTop).paritySequences();

      expect(
        _cubeMoves(yellow.first),
        "L D' L' D' L D L U L' D' L U' L' D2 L' D'",
      );
      expect(_cubeMoves(red.last), "D R D' F' D R2 D' R2 D' F D R D R2 D' R'");
    });
  });

  group('sequenza scritta', () {
    test('la lettera degli spigoli è setup, T-perm e annullamento', () {
      final planner = _planner();
      for (final letter in edgeLetters) {
        final setup = manager.edgeSetup(letter)!;
        final expected = SetupAlgorithm([
          ...setup.moves,
          ...manager.edgeAlgorithm.moves,
          ...setup.inverse.moves,
        ]);

        final sequence = planner.edgeSequence(letter);

        expect(SetupAlgorithm(sequence.written), expected, reason: letter);
      }
    });

    test('la lettera degli angoli è setup, Y-perm e annullamento', () {
      final planner = _planner();
      for (final letter in cornerLetters) {
        final setup = manager.cornerSetup(letter)!;
        final expected = SetupAlgorithm([
          ...setup.moves,
          ...manager.cornerAlgorithm.moves,
          ...setup.inverse.moves,
        ]);

        final sequence = planner.cornerSequence(letter);

        expect(SetupAlgorithm(sequence.written), expected, reason: letter);
      }
    });

    test("la sequenza parte dall'orientazione del pianificatore", () {
      for (final held in Orientation.all) {
        final planner = _planner(held);

        expect(planner.edgeSequence('A').start, held);
        expect(planner.cornerSequence('B').start, held);
        for (final sequence in planner.paritySequences()) {
          expect(sequence.start, held);
        }
      }
    });
  });

  // Ogni lettera, con il cubo tenuto in tutte le 24 orientazioni: la forma
  // del cubo, eseguita su un cubo risolto, scambia il buffer con il pezzo
  // della lettera (e i loro sticker compagni), fa solo l'effetto fisso
  // dell'algoritmo sull'altro tipo di pezzo e lascia il cubo come prima.
  group('effetto delle lettere degli spigoli', () {
    for (final letter in edgeLetters) {
      test('lettera $letter: scambia il buffer con il suo spigolo', () {
        final swap = _edgeSwap(edgeBuffer, edgePlace(letter));
        final corners = _changes(_tPermCorners);
        for (final held in Orientation.all) {
          final sequence = _planner(held).edgeSequence(letter);
          final state = CubeState.solved.applyAll(sequence.cubeMoves);
          final reason = 'cubo tenuto come $held';

          expect(_changedEdges(state), _relabeled(swap, held), reason: reason);
          expect(
            _changedCorners(state),
            _relabeled(corners, held),
            reason: reason,
          );
          expect(sequence.end, held, reason: reason);
        }
      });
    }
  });

  group('effetto delle lettere degli angoli', () {
    for (final letter in cornerLetters) {
      test('lettera $letter: scambia il buffer con il suo angolo', () {
        final swap = _cornerSwap(cornerBuffer, cornerPlace(letter));
        final edges = _changes(_yPermEdges);
        for (final held in Orientation.all) {
          final sequence = _planner(held).cornerSequence(letter);
          final state = CubeState.solved.applyAll(sequence.cubeMoves);
          final reason = 'cubo tenuto come $held';

          expect(
            _changedCorners(state),
            _relabeled(swap, held),
            reason: reason,
          );
          expect(_changedEdges(state), _relabeled(edges, held), reason: reason);
          expect(sequence.end, held, reason: reason);
        }
      });
    }
  });

  group('scorciatoie degli spigoli', () {
    test('ci sono solo per A (due) e per C (una)', () {
      final planner = _planner();

      final counts = {
        for (final letter in scheme.letters)
          if (planner.edgeShortcutSequences(letter).isNotEmpty)
            letter: planner.edgeShortcutSequences(letter).length,
      };

      expect(counts, {'A': 2, 'C': 1});
    });

    test('la prima è quella predefinita del gestore', () {
      final planner = _planner();

      final first = planner.edgeShortcutSequences('A').first;

      expect(SetupAlgorithm(first.written), manager.edgeShortcuts('A').first);
    });

    test('ognuna scambia il buffer con lo spigolo, in ogni orientazione', () {
      final corners = _changes(_tPermCorners);
      for (final letter in ['A', 'C']) {
        final swap = _edgeSwap(edgeBuffer, edgePlace(letter));
        for (final held in Orientation.all) {
          for (final sequence in _planner(held).edgeShortcutSequences(letter)) {
            final state = CubeState.solved.applyAll(sequence.cubeMoves);
            final reason = '$letter: $sequence, cubo tenuto come $held';

            expect(
              _changedEdges(state),
              _relabeled(swap, held),
              reason: reason,
            );
            expect(
              _changedCorners(state),
              _relabeled(corners, held),
              reason: reason,
            );
            expect(sequence.end, held, reason: reason);
          }
        }
      }
    });
  });

  group('parità', () {
    test('ci sono due algoritmi e il primo è quello predefinito', () {
      final sequences = _planner().paritySequences();

      expect(sequences, hasLength(2));
      expect(SetupAlgorithm(sequences.first.written), manager.parityAlgorithm);
    });

    test('ognuno scambia le due coppie, in ogni orientazione', () {
      final edges = _changes(_yPermEdges);
      final corners = _changes(_tPermCorners);
      for (final held in Orientation.all) {
        for (final sequence in _planner(held).paritySequences()) {
          final state = CubeState.solved.applyAll(sequence.cubeMoves);
          final reason = '$sequence, cubo tenuto come $held';

          expect(_changedEdges(state), _relabeled(edges, held), reason: reason);
          expect(
            _changedCorners(state),
            _relabeled(corners, held),
            reason: reason,
          );
          expect(sequence.end, held, reason: reason);
        }
      }
    });
  });

  // Le lettere della memo di uno stato, eseguite una dopo l'altra con le
  // sequenze del pianificatore, rimettono a posto i pezzi: la memo e la
  // conversione vanno d'accordo per ogni orientazione.
  group('lettere della memo', () {
    final scrambles = [_flatScrambleA, _flatScrambleB, scrambleNotation];
    final solved = CubeState.solved;
    for (final scramble in scrambles) {
      test('scramble $scramble: spigoli e angoli tornano a posto', () {
        final state = solved.applyAll(readMoves(scramble));
        for (final held in Orientation.all) {
          final planner = _planner(held);
          final edges = state.applyAll([
            for (final letter in planner.edgeMemo(state))
              ...planner.edgeSequence(letter).cubeMoves,
          ]);
          final corners = state.applyAll([
            for (final letter in planner.cornerMemo(state))
              ...planner.cornerSequence(letter).cubeMoves,
          ]);
          final reason = 'cubo tenuto come $held';

          expect(edges.edgePermutation, solved.edgePermutation, reason: reason);
          expect(edges.edgeOrientation, solved.edgeOrientation, reason: reason);
          expect(
            corners.cornerPermutation,
            solved.cornerPermutation,
            reason: reason,
          );
          expect(
            corners.cornerOrientation,
            solved.cornerOrientation,
            reason: reason,
          );
        }
      });
    }
  });

  group('errori', () {
    test('gli sticker del buffer non hanno una sequenza', () {
      final planner = _planner();

      expect(() => planner.edgeSequence('B'), throwsArgumentError);
      expect(() => planner.edgeSequence('M'), throwsArgumentError);
      for (final letter in ['A', 'E', 'R']) {
        expect(() => planner.cornerSequence(letter), throwsArgumentError);
      }
    });

    test('una lettera fuori dallo schema è un errore', () {
      final planner = _planner();

      expect(() => planner.edgeSequence('Z'), throwsArgumentError);
      expect(() => planner.cornerSequence('Z'), throwsArgumentError);
      expect(() => planner.edgeShortcutSequences('Z'), throwsArgumentError);
    });

    test('con un altro buffer degli spigoli non ci sono le sequenze', () {
      final planner = SolutionPlanner(
        scheme: scheme,
        orientation: Orientation.standard,
        edgeBuffer: 'D',
      );

      expect(() => planner.edgeSequence('A'), throwsStateError);
      expect(() => planner.edgeShortcutSequences('A'), throwsStateError);
      expect(() => planner.paritySequences(), throwsStateError);
      expect(planner.cornerSequence('B').written, isNotEmpty);
    });

    test('con un altro buffer degli angoli non ci sono le sequenze', () {
      final planner = SolutionPlanner(
        scheme: scheme,
        orientation: Orientation.standard,
        cornerBuffer: 'A',
      );

      expect(() => planner.cornerSequence('B'), throwsStateError);
      expect(() => planner.paritySequences(), throwsStateError);
      expect(planner.edgeSequence('A').written, isNotEmpty);
    });
  });

  group('gestore delle setup moves', () {
    test('senza gestore si usano i dati di default', () {
      final planner = _planner();

      expect(planner.setupMoves.edgeAlgorithm, manager.edgeAlgorithm);
      expect(planner.setupMoves.cornerAlgorithm, manager.cornerAlgorithm);
    });

    test('con un gestore dato si usa proprio quello', () {
      final given = SetupMovesManager();

      final planner = SolutionPlanner(
        scheme: scheme,
        orientation: Orientation.standard,
        setupMoves: given,
      );

      expect(planner.setupMoves, same(given));
    });
  });
}
