import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

import '../fixtures/entity_shortcuts.dart';
import '../fixtures/move_text.dart';

// I valori attesi vengono da un modello indipendente in Python: gli sticker di
// un cubo fisico in 3D, con le mosse come rotazioni vere dello strato. L'utente
// che tiene il cubo in un'orientazione è la rotazione di tutto il cubo, che
// porta in alto e davanti le facce date; i nomi dell'utente sono quelli di
// dove punta la normale di ogni faccia. Nessuna tabella di Orientation entra
// nel calcolo. Il passaggio dalle facce ai pezzi usa la numerazione di
// Kociemba, controllata sulle sei mosse di CubeState e su 300 sequenze con
// l'equivalente di kociembaFacelets. Lo stesso calcolo, scritto come il codice
// di Orientation.userStateFor, dà le stesse risposte del modello su 1440
// combinazioni di orientazione e sequenza.

/// Un caso del modello: lo stato del cubo dopo [moves], eseguite nel
/// riferimento del cubo, visto da chi tiene il cubo con la faccia del cubo
/// [top] in alto e [front] davanti.
///
/// Le quattro liste sono lo stato nel riferimento dell'utente. [seen] sono i
/// 54 colori che l'utente vede, nell'ordine di Kociemba (facce U, R, F, D, L,
/// B dell'utente, nove caselle ciascuna), ognuno scritto con la lettera della
/// faccia del cubo a cui appartiene il centro di quel colore.
typedef _ModelCase = ({
  Face top,
  Face front,
  String moves,
  List<int> cornerPermutation,
  List<int> cornerOrientation,
  List<int> edgePermutation,
  List<int> edgeOrientation,
  String seen,
});

const _modelCases = <_ModelCase>[
  (
    top: Face.down,
    front: Face.front,
    moves: scrambleNotation,
    cornerPermutation: [1, 6, 3, 5, 2, 0, 4, 7],
    cornerOrientation: [0, 0, 2, 0, 1, 0, 1, 2],
    edgePermutation: [2, 5, 6, 10, 7, 9, 8, 1, 3, 11, 0, 4],
    edgeOrientation: [1, 0, 0, 1, 0, 1, 1, 0, 0, 1, 0, 1],
    seen: 'BRUUDRUUDFDFBLURBBBFRLFDFFDDRBLUULDLLRRLRBFFLRBDLBDUFU',
  ),
  (
    top: Face.up,
    front: Face.right,
    moves: scrambleNotation,
    cornerPermutation: [2, 6, 4, 3, 7, 0, 5, 1],
    cornerOrientation: [1, 0, 1, 2, 2, 0, 0, 0],
    edgePermutation: [6, 10, 9, 0, 8, 1, 2, 5, 7, 11, 4, 3],
    edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0],
    seen: 'BULRUDDLLUFUDBLDBRLFFBRLRRLUUBUDRDRUDFFDFLRFBBBRULBFDF',
  ),
  (
    top: Face.front,
    front: Face.down,
    moves: scrambleNotation,
    cornerPermutation: [7, 0, 4, 1, 5, 3, 6, 2],
    cornerOrientation: [0, 2, 2, 0, 1, 1, 2, 1],
    edgePermutation: [6, 3, 5, 0, 9, 4, 10, 1, 11, 8, 7, 2],
    edgeOrientation: [1, 0, 1, 0, 0, 0, 1, 0, 0, 1, 1, 1],
    seen: 'DFFDFLRFBRBLRRFLLFDUURDUURBRBDLBDUFURBFBLDBUFDRBLUULDL',
  ),
  (
    top: Face.left,
    front: Face.front,
    moves: scrambleNotation,
    cornerPermutation: [6, 5, 4, 3, 1, 7, 2, 0],
    cornerOrientation: [0, 1, 2, 2, 0, 0, 0, 1],
    edgePermutation: [11, 10, 6, 0, 1, 3, 4, 2, 5, 8, 7, 9],
    edgeOrientation: [0, 0, 1, 1, 1, 1, 0, 0, 1, 0, 1, 0],
    seen: 'FUBDLBFBRBULRUDDLLRDDFFFBLFRBLRRFLLFURDRDUBUUULRFBBUDD',
  ),
  (
    top: Face.back,
    front: Face.down,
    moves: scrambleNotation,
    cornerPermutation: [6, 0, 7, 3, 5, 2, 4, 1],
    cornerOrientation: [1, 1, 1, 2, 2, 0, 0, 2],
    edgePermutation: [11, 2, 8, 5, 1, 7, 0, 6, 9, 10, 4, 3],
    edgeOrientation: [1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 1],
    seen: 'UFUDBLDBRFUBDLBFBRBRUUDRUUDBFRLFDFFDFLLFRRLBRLDLUULBRD',
  ),
  (
    top: Face.right,
    front: Face.back,
    moves: scrambleNotation,
    cornerPermutation: [7, 5, 0, 6, 4, 3, 2, 1],
    cornerOrientation: [1, 0, 0, 0, 2, 2, 1, 0],
    edgePermutation: [7, 6, 0, 5, 8, 4, 2, 9, 10, 1, 11, 3],
    edgeOrientation: [1, 0, 0, 1, 0, 1, 1, 0, 0, 1, 0, 1],
    seen: 'RBLRRFLLFLLDDURLUBDDUBBFRLUFUBDLBFBRUUBUDRDRUFLBFFFDDR',
  ),
  (
    top: Face.down,
    front: Face.front,
    moves: tPermNotation,
    cornerPermutation: [0, 1, 2, 3, 4, 6, 5, 7],
    cornerOrientation: [0, 0, 0, 0, 0, 0, 0, 0],
    edgePermutation: [0, 1, 2, 3, 6, 5, 4, 7, 8, 9, 10, 11],
    edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    seen: 'DDDDDDDDDLLLLLLLRLFFFFFFRFFUUUUUUUUURRRRRRFLBBBBBBBBBR',
  ),
  (
    top: Face.up,
    front: Face.right,
    moves: tPermNotation,
    cornerPermutation: [1, 0, 2, 3, 4, 5, 6, 7],
    cornerOrientation: [0, 0, 0, 0, 0, 0, 0, 0],
    edgePermutation: [0, 3, 2, 1, 4, 5, 6, 7, 8, 9, 10, 11],
    edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    seen: 'UUUUUUUUURBBBBBBBBBLFRRRRRRDDDDDDDDDFFRFFFFFFLRLLLLLLL',
  ),
];

/// Lo stato del cubo dopo le mosse in notazione [notation].
CubeState _stateAfter(String notation) =>
    CubeState.solved.applyAll(readMoves(notation));

/// La faccia con la lettera di notazione [letter].
Face _faceWithLetter(String letter) =>
    Face.values.firstWhere((face) => face.letter == letter);

void main() {
  group('Orientation.userStateFor: casi semplici', () {
    test("nell'orientazione standard lo stato non cambia", () {
      final state = _stateAfter(scrambleNotation);

      expect(Orientation.standard.userStateFor(state), state);
    });

    test('il cubo risolto resta risolto in tutte le 24 orientazioni', () {
      for (final orientation in Orientation.all) {
        expect(
          orientation.userStateFor(CubeState.solved),
          CubeState.solved,
          reason: '$orientation, cubo risolto',
        );
      }
    });

    test('uno stato non risolto resta non risolto in tutte le 24', () {
      final states = [_stateAfter(scrambleNotation), _stateAfter('R')];
      for (final orientation in Orientation.all) {
        for (final state in states) {
          expect(
            orientation.userStateFor(state).isSolved,
            isFalse,
            reason: '$orientation $state',
          );
        }
      }
    });

    test("con z2 la L del cubo è la R dell'utente", () {
      final z2 = Orientation.fromTopAndFront(top: Face.down, front: Face.front);

      expect(z2.userStateFor(_stateAfter('L')), _stateAfter('R'));
    });

    test("con z2 la sexy move dell'utente arriva dal cubo come L D L' D'", () {
      final z2 = Orientation.fromTopAndFront(top: Face.down, front: Face.front);

      expect(
        z2.userStateFor(_stateAfter("L D L' D'")),
        _stateAfter("R U R' U'"),
      );
    });

    test("con y la B del cubo è la R dell'utente", () {
      final y = Orientation.fromTopAndFront(top: Face.up, front: Face.right);

      expect(y.userStateFor(_stateAfter('B')), _stateAfter('R'));
    });
  });

  group('Orientation.userStateFor: come nel modello', () {
    test("i pezzi nel riferimento dell'utente", () {
      for (final c in _modelCases) {
        final orientation = Orientation.fromTopAndFront(
          top: c.top,
          front: c.front,
        );

        expect(
          orientation.userStateFor(_stateAfter(c.moves)),
          stateFromPieces(
            c.cornerPermutation,
            c.cornerOrientation,
            c.edgePermutation,
            c.edgeOrientation,
          ),
          reason: '$orientation, ${c.moves}',
        );
      }
    });

    test("i colori che l'utente vede", () {
      for (final c in _modelCases) {
        final orientation = Orientation.fromTopAndFront(
          top: c.top,
          front: c.front,
        );
        final user = orientation.userStateFor(_stateAfter(c.moves));
        final named = kociembaFacelets(
          cp: user.cornerPermutation,
          co: user.cornerOrientation,
          ep: user.edgePermutation,
          eo: user.edgeOrientation,
        );
        // Ogni casella ha il nome di una posizione dell'utente: il suo colore
        // è quello del centro della faccia del cubo che ci sta.
        final seen = [
          for (final letter in named.split(''))
            orientation.cubeFaceAt(_faceWithLetter(letter)).letter,
        ].join();

        expect(seen, c.seen, reason: '$orientation, ${c.moves}');
      }
    });
  });

  group('Orientation.userStateFor: le mosse scritte', () {
    final states = [
      CubeState.solved,
      _stateAfter(scrambleNotation),
      _stateAfter(tPermNotation),
    ];

    for (final orientation in Orientation.all) {
      test('$orientation: la mossa scritta dà lo stesso stato nei due '
          'riferimenti', () {
        for (var index = 0; index < states.length; index++) {
          final state = states[index];
          for (final face in Face.values) {
            for (final turn in Turn.values) {
              final written = FaceMove(face, turn);
              final viaCube = orientation.userStateFor(
                state.apply(orientation.cubeMoveFor(written)),
              );
              final viaUser = orientation
                  .userStateFor(state)
                  .apply(Move(face, turn));

              expect(
                viaCube,
                viaUser,
                reason: '$orientation, $written, stato $index',
              );
            }
          }
        }
      });
    }
  });
}
