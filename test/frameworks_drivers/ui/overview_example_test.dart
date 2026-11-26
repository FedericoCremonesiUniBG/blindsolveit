import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';

// I dati d'esempio delle repliche della panoramica (card #77): devono essere
// coerenti tra loro, perché le repliche mostrino schermate verosimili.

void main() {
  group('OverviewExample: cubo', () {
    test('il cubo è il risolto con le quattro mosse', () {
      expect(OverviewExample.cubeMoves, hasLength(4));
      expect(
        OverviewExample.cubeState,
        CubeState.solved.applyAll(OverviewExample.cubeMoves),
      );
    });

    test('il cubo non è risolto, ma le mosse inverse lo risolvono', () {
      final undo = [
        for (final move in OverviewExample.cubeMoves.reversed) move.inverse,
      ];

      expect(OverviewExample.cubeState.isSolved, isFalse);
      expect(OverviewExample.cubeState.applyAll(undo).isSolved, isTrue);
    });

    test('i due cubi hanno nomi diversi e la batteria è una percentuale', () {
      expect(OverviewExample.cubeName, isNot(OverviewExample.otherCubeName));
      expect(OverviewExample.battery, inInclusiveRange(1, 100));
    });
  });

  group('OverviewExample: scramble', () {
    test('lo scramble si legge in notazione, in otto mosse', () {
      expect(WrittenMove.parseAll(OverviewExample.scramble), hasLength(8));
    });

    test('i passi sono quelli dello scramble', () {
      final notations = [
        for (final step in OverviewExample.scrambleSteps) step.notation,
      ];

      expect(notations.join(' '), OverviewExample.scramble);
    });

    test('i primi tre passi sono fatti e gli altri da fare', () {
      final statuses = [
        for (final step in OverviewExample.scrambleSteps) step.status,
      ];

      expect(statuses, [
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.pending,
        ScrambleMoveStatus.pending,
        ScrambleMoveStatus.pending,
        ScrambleMoveStatus.pending,
        ScrambleMoveStatus.pending,
      ]);
    });

    test('il cronometro è a 41,3 secondi', () {
      expect(
        OverviewExample.timer,
        const Duration(seconds: 41, milliseconds: 300),
      );
    });
  });

  group('OverviewExample: solve', () {
    test('sono tre, con i tre esiti, dalla più recente', () {
      final solves = OverviewExample.solves;

      expect(
        [for (final solve in solves) solve.outcome],
        [Outcome.success, Outcome.plusTwo, Outcome.dnf],
      );
      for (var i = 1; i < solves.length; i++) {
        expect(solves[i - 1].savedAt.isAfter(solves[i].savedAt), isTrue);
      }
    });

    test('le date di salvataggio sono in UTC', () {
      for (final solve in OverviewExample.solves) {
        expect(solve.savedAt.isUtc, isTrue);
      }
    });

    test('il totale è memo più esecuzione', () {
      expect(
        OverviewExample.successSolve.total,
        const Duration(seconds: 91, milliseconds: 148),
      );
      expect(
        OverviewExample.plusTwoSolve.total,
        const Duration(seconds: 93, milliseconds: 760),
      );
      expect(
        OverviewExample.dnfSolve.total,
        const Duration(minutes: 1, seconds: 47, milliseconds: 185),
      );
    });

    test('il tempo ufficiale: totale, con due secondi in più, nessuno', () {
      expect(
        OverviewExample.successSolve.official,
        OverviewExample.successSolve.total,
      );
      expect(
        OverviewExample.plusTwoSolve.official,
        const Duration(seconds: 95, milliseconds: 760),
      );
      expect(OverviewExample.dnfSolve.official, isNull);
    });

    test('solo il +2 ha la penalità', () {
      expect(OverviewExample.successSolve.officialExtra, isNull);
      expect(
        OverviewExample.plusTwoSolve.officialExtra,
        const Duration(seconds: 2),
      );
      expect(OverviewExample.dnfSolve.officialExtra, isNull);
    });

    test('solo il DNF ha le cause, più di una, e la nota', () {
      expect(OverviewExample.dnfSolve.causes, {
        ErrorCause.memo,
        ErrorCause.recall,
      });
      expect(OverviewExample.dnfSolve.note, isNotEmpty);
      for (final solve in [
        OverviewExample.successSolve,
        OverviewExample.plusTwoSolve,
      ]) {
        expect(solve.causes, isEmpty);
        expect(solve.note, isEmpty);
      }
    });
  });

  group('OverviewExample: blocchi della revisione', () {
    /// Controlla che [undo] sia l'inverso di [setup], mossa per mossa.
    void expectUndo(List<String> setup, List<String> undo) {
      final first = WrittenMove.parseAll(setup.join(' ')).single;
      final second = WrittenMove.parseAll(undo.join(' ')).single;

      expect(second.symbol, first.symbol);
      expect(second.turn, first.turn.inverse);
    }

    test('le mosse di tutte le parti si leggono in notazione', () {
      for (final moves in [
        OverviewExample.edgeBlockSetup,
        OverviewExample.edgeBlockAlgorithm,
        OverviewExample.edgeBlockUndo,
        OverviewExample.cornerBlockSetup,
        OverviewExample.cornerBlockAlgorithm,
        OverviewExample.cornerBlockUndo,
      ]) {
        expect(WrittenMove.parseAll(moves.join(' ')), hasLength(moves.length));
      }
    });

    test("l'annullamento è l'inverso del setup", () {
      expectUndo(OverviewExample.edgeBlockSetup, OverviewExample.edgeBlockUndo);
      expectUndo(
        OverviewExample.cornerBlockSetup,
        OverviewExample.cornerBlockUndo,
      );
    });

    test('le lettere dei blocchi sono lettere di Speffz', () {
      expect(
        () => LetterPair(
          OverviewExample.edgeBlockLetter,
          OverviewExample.cornerBlockLetter,
        ),
        returnsNormally,
      );
    });
  });

  group('OverviewExample: trascrizione, setup e algoritmi', () {
    test('la trascrizione ha le mosse che dice di avere', () {
      expect(
        WrittenMove.parseAll(OverviewExample.transcription),
        hasLength(OverviewExample.transcriptionMoves),
      );
    });

    test('le voci sono due setup di spigoli, uno di angoli, un algoritmo', () {
      final kinds = [
        for (final (entry, _) in OverviewExample.setupRows) entry.kind,
      ];

      expect(kinds, [
        SetupMovesKind.edgeSetup,
        SetupMovesKind.edgeSetup,
        SetupMovesKind.cornerSetup,
        SetupMovesKind.edgeAlgorithm,
      ]);
    });

    test('le mosse di ogni voce si leggono in notazione', () {
      for (final (_, moves) in OverviewExample.setupRows) {
        expect(WrittenMove.parseAll(moves), isNotEmpty, reason: moves);
      }
    });

    test('la voce modificata è la prima, con le sue mosse', () {
      final (entry, moves) = OverviewExample.setupRows.first;

      expect(OverviewExample.editedEntry, entry);
      expect(OverviewExample.editedMoves, moves);
    });
  });

  group('OverviewExample: associazioni', () {
    test('la tabella ha quattro righe di quattro colonne', () {
      expect(OverviewExample.tableLetters, hasLength(4));
      expect(OverviewExample.tableWords, hasLength(4));
      for (final row in OverviewExample.tableWords) {
        expect(row, hasLength(4));
      }
    });

    test('in tabella ci sono dieci parole e sei coppie senza', () {
      final cells = [for (final row in OverviewExample.tableWords) ...row];

      expect(cells.whereType<String>(), hasLength(10));
      expect(cells.where((word) => word == null), hasLength(6));
    });

    test('le associazioni sono undici: la tabella e la coppia mostrata', () {
      expect(OverviewExample.associations.filledCount, 11);
    });

    test('la coppia mostrata ha la sua parola e non è nella tabella', () {
      final pair = LetterPair(
        OverviewExample.pairFirst,
        OverviewExample.pairSecond,
      );

      expect(
        OverviewExample.associations.wordOf(pair),
        OverviewExample.pairWord,
      );
      expect(OverviewExample.tableLetters, isNot(contains(pair.first)));
    });

    test('ogni parola sta nella coppia della sua cella', () {
      final associations = OverviewExample.associations;

      expect(associations.wordOf(LetterPair('A', 'B')), 'Abete');
      expect(associations.wordOf(LetterPair('A', 'D')), 'Addio');
      expect(associations.wordOf(LetterPair('B', 'A')), 'Babà');
      expect(associations.wordOf(LetterPair('C', 'D')), 'Corda');
      expect(associations.wordOf(LetterPair('D', 'C')), 'Dolce');
    });

    test('le coppie senza parola sono AA, BB, CA, CC, DB e DD', () {
      final associations = OverviewExample.associations;

      for (final pair in ['AA', 'BB', 'CA', 'CC', 'DB', 'DD']) {
        expect(
          associations.wordOf(LetterPair(pair[0], pair[1])),
          isNull,
          reason: pair,
        );
      }
    });
  });
}
