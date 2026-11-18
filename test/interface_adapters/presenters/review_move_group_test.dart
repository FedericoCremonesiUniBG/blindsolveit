import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/interface_adapters/presenters/review_move_group.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Le mosse con le notazioni [notations], dal posto [first], le [flagged] (dei
/// posti) in evidenza.
List<ReviewMove> _moves(
  List<String> notations, {
  int first = 0,
  Set<int> flagged = const {},
}) => [
  for (var offset = 0; offset < notations.length; offset++)
    ReviewMove(
      index: first + offset,
      notation: notations[offset],
      elapsed: Duration(milliseconds: 100 * offset),
      isFlagged: flagged.contains(first + offset),
    ),
];

List<String> _notationsOf(List<ReviewMove> moves) => [
  for (final group in groupHalfTurns(moves)) group.notation,
];

void main() {
  group('ReviewMoveGroup', () {
    test('una mossa sola ha la sua notazione e il suo posto', () {
      final group = ReviewMoveGroup(_moves(["U'"], first: 5));

      expect(group.notation, "U'");
      expect(group.isHalfTurn, isFalse);
      expect(group.firstIndex, 5);
      expect(group.lastIndex, 5);
    });

    test('due quarti antiorari uguali sono un mezzo giro', () {
      final group = ReviewMoveGroup(_moves(["L'", "L'"], first: 3));

      expect(group.notation, 'L2');
      expect(group.isHalfTurn, isTrue);
      expect(group.firstIndex, 3);
      expect(group.lastIndex, 4);
    });

    test('due quarti orari uguali sono un mezzo giro', () {
      expect(ReviewMoveGroup(_moves(['F', 'F'])).notation, 'F2');
    });

    test('è in evidenza se lo è anche una sola delle sue mosse', () {
      expect(
        ReviewMoveGroup(_moves(['R', 'R'], flagged: const {1})).isFlagged,
        isTrue,
      );
      expect(
        ReviewMoveGroup(_moves(['R', 'R'], flagged: const {0})).isFlagged,
        isTrue,
      );
      expect(ReviewMoveGroup(_moves(['R', 'R'])).isFlagged, isFalse);
    });

    test('contiene i posti delle sue mosse e nessun altro', () {
      final group = ReviewMoveGroup(_moves(['D', 'D'], first: 4));

      expect(group.contains(3), isFalse);
      expect(group.contains(4), isTrue);
      expect(group.contains(5), isTrue);
      expect(group.contains(6), isFalse);
    });

    test('le sue mosse non si possono cambiare da fuori', () {
      final group = ReviewMoveGroup(_moves(['U']));

      expect(() => group.moves.clear(), throwsUnsupportedError);
    });

    test('non esiste un gruppo vuoto o di tre mosse', () {
      expect(() => ReviewMoveGroup(const []), throwsAssertionError);
      expect(
        () => ReviewMoveGroup(_moves(['R', 'R', 'R'])),
        throwsAssertionError,
      );
    });
  });

  group('groupHalfTurns', () {
    test('senza mosse non dà gruppi', () {
      expect(groupHalfTurns(const []), isEmpty);
    });

    test('mosse diverse restano ognuna per conto suo', () {
      expect(_notationsOf(_moves(['U', 'R', "U'", 'F'])), [
        'U',
        'R',
        "U'",
        'F',
      ]);
    });

    test('due quarti uguali nel mezzo diventano un mezzo giro', () {
      expect(_notationsOf(_moves(['U', 'R', 'R', 'F'])), ['U', 'R2', 'F']);
      expect(_notationsOf(_moves(['U', "L'", "L'", 'F'])), ['U', 'L2', 'F']);
    });

    test('due quarti che si annullano restano separati', () {
      expect(_notationsOf(_moves(['R', "R'", 'U'])), ['R', "R'", 'U']);
      expect(_notationsOf(_moves(["F'", 'F'])), ["F'", 'F']);
    });

    test('due quarti in direzioni opposte non si uniscono tra loro', () {
      expect(_notationsOf(_moves(['L', "L'", "L'"])), ['L', 'L2']);
      expect(_notationsOf(_moves(["L'", 'L', 'L'])), ["L'", 'L2']);
    });

    test('tre quarti uguali sono un mezzo giro e una mossa', () {
      expect(_notationsOf(_moves(['R', 'R', 'R'])), ['R2', 'R']);
    });

    test('quattro quarti uguali sono due mezzi giri', () {
      expect(_notationsOf(_moves(['R', 'R', 'R', 'R'])), ['R2', 'R2']);
    });

    test('un mezzo giro già scritto non si unisce a un altro', () {
      expect(_notationsOf(_moves(['R2', 'R2'])), ['R2', 'R2']);
    });

    test('mosse con posti non consecutivi non si uniscono', () {
      final moves = [
        ..._moves(['R'], first: 0),
        ..._moves(['R'], first: 2),
      ];

      expect(_notationsOf(moves), ['R', 'R']);
    });

    test('i gruppi coprono tutte le mosse, una volta, in ordine', () {
      final moves = _moves(['U', 'U', 'R', 'F', 'F', 'F', "B'", "B'"]);

      final indexes = [
        for (final group in groupHalfTurns(moves))
          for (final move in group.moves) move.index,
      ];

      expect(indexes, [for (var index = 0; index < 8; index++) index]);
    });

    test('una mossa che comincia un gruppo porta il suo posto', () {
      final groups = groupHalfTurns(_moves(['U', 'R', 'R', 'F']));

      expect([for (final group in groups) group.firstIndex], [0, 1, 3]);
      expect([for (final group in groups) group.lastIndex], [0, 2, 3]);
    });
  });
}
