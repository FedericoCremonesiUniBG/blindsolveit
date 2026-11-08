import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/paired_move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/slice_move_pairer.dart';

import '../fixtures/move_text.dart';
import '../fixtures/stream_helpers.dart';

// Le coppie e gli intervalli vengono dal prototipo #13 (diario di F1): una M,
// una E o una S arriva come due mosse di facce opposte con versi opposti, in
// qualunque ordine, a 0-24 ms l'una dall'altra sull'orologio del cubo; tra due
// mosse consecutive di gesti diversi passano da 47 ms in su (nel registro da 59
// a 211 ms). M2, E2 e S2 arrivano come quattro quarti di giro: R' L L R', D' U
// D' U, F' B F' B, con 68-72 ms, 98 ms e 410 ms tra le due coppie.

/// Il tempo che basta perché scada l'attesa di una mossa (40 ms), con margine.
const _expiry = Duration(milliseconds: 100);

/// Una mossa in notazione con il suo istante, per esempio `("L'", 11)`.
typedef _At = (String, int);

/// La mossa [notation] all'istante [timestamp].
TimedMove _at(String notation, int timestamp) =>
    TimedMove(readMoves(notation).single, timestamp);

/// Una mossa consegnata, scritta per i confronti: `R@120` per una mossa sola,
/// `M'@0(R' L)` per una mossa dello strato centrale con le sue due mosse.
String _describe(PairedMove paired) {
  final moves = paired.moves.join(' ');
  if (paired is CubeSliceMove) {
    return '${paired.notation}@${paired.timestamp}($moves)';
  }
  return '$moves@${paired.timestamp}';
}

/// Una coppia di facce opposte: le due mosse, in ordine di arrivo, e la mossa
/// dello strato centrale che formano.
typedef _Pair = (String, String, String);

const _pairs = <_Pair>[
  ('R', "L'", 'M'),
  ("L'", 'R', 'M'),
  ("R'", 'L', "M'"),
  ('L', "R'", "M'"),
  ('U', "D'", 'E'),
  ("D'", 'U', 'E'),
  ("U'", 'D', "E'"),
  ('D', "U'", "E'"),
  ("F'", 'B', 'S'),
  ('B', "F'", 'S'),
  ('F', "B'", "S'"),
  ("B'", 'F', "S'"),
];

/// Due mosse consecutive, vicine nel tempo, che non formano una coppia.
const _notPairs = <(String, String)>[
  ('R', 'R'),
  ('R', "R'"),
  ("L'", 'L'),
  ('R', 'L'),
  ("R'", "L'"),
  ('U', 'D'),
  ('F', 'B'),
  ('R', 'U'),
  ('R', "U'"),
  ('R2', 'L2'),
  ('R', 'L2'),
];

const _gestureLog = <(String, int)>[
  ('L', 0),
  ("R'", 7),
  ('L', 168),
  ("D'", 290),
  ('R', 403),
  ("L'", 414),
  ('D', 565),
  ("U'", 580),
  ("L'", 748),
  ('R', 767),
  ("B'", 862),
  ('D', 1013),
  ("U'", 1086),
  ('L', 1230),
  ('D', 1352),
  ("U'", 1372),
  ("R'", 1538),
  ('L', 1545),
  ("L'", 1720),
  ("U'", 1772),
  ('D', 1774),
  ('D', 1952),
  ("U'", 2009),
  ('D', 2020),
  ('B', 2142),
  ("U'", 2311),
  ("L'", 2467),
  ('D', 2598),
  ("U'", 2789),
  ("B'", 2894),
  ('B', 3012),
  ("F'", 3013),
  ('R', 3186),
  ("L'", 3188),
  ('B', 3305),
  ("F'", 3316),
  ('U', 3402),
  ("D'", 3415),
];

const _gestureLogExpected = <String>[
  "M'@0(L R')",
  'L@168',
  "D'@290",
  "M@403(R L')",
  "E'@565(D U')",
  "M@748(L' R)",
  "B'@862",
  'D@1013',
  "U'@1086",
  'L@1230',
  "E'@1352(D U')",
  "M'@1538(R' L)",
  "L'@1720",
  "E'@1772(U' D)",
  'D@1952',
  "E'@2009(U' D)",
  'B@2142',
  "U'@2311",
  "L'@2467",
  'D@2598',
  "U'@2789",
  "B'@2894",
  "S@3012(B F')",
  "M@3186(R L')",
  "S@3305(B F')",
  "E@3402(U D')",
];

void main() {
  late StreamController<TimedMove> source;
  late SliceMovePairer pairer;
  late List<PairedMove> received;

  /// Fa arrivare le mosse [moves] una dopo l'altra, senza attese, e lascia
  /// passare gli eventi in coda.
  Future<void> feed(List<_At> moves) async {
    for (final (notation, timestamp) in moves) {
      source.add(_at(notation, timestamp));
    }
    await settle();
  }

  /// Chiude il flusso di partenza: la mossa ancora in attesa si consegna
  /// subito, senza aspettare i 40 ms.
  Future<void> finish() async {
    await source.close();
    await settle();
  }

  List<String> delivered() => received.map(_describe).toList();

  setUp(() {
    source = StreamController<TimedMove>.broadcast();
    pairer = SliceMovePairer(source.stream);
    received = collect(pairer.moves);
  });

  tearDown(() async {
    await pairer.dispose();
    await source.close();
  });

  group('SliceMovePairer', () {
    group('le sei coppie', () {
      for (final (first, second, notation) in _pairs) {
        test('$first poi $second è $notation', () async {
          await feed([(first, 0), (second, 11)]);

          expect(delivered(), ['$notation@0($first $second)']);
        });
      }

      test('le coppie coincidono con le mosse di MoveSequence per M, E, S', () {
        for (final (first, second, notation) in _pairs) {
          expect(
            MoveSequence.parse(notation).cubeMoves,
            unorderedEquals(readMoves('$first $second')),
            reason: '$first $second',
          );
        }
      });

      test('la mossa dello strato centrale conserva i suoi dati', () async {
        await feed([("L'", 5), ('R', 20)]);

        final slice = received.single as CubeSliceMove;
        expect(slice.slice, Slice.middle);
        expect(slice.turn, Turn.clockwise);
        expect(slice.moves, readMoves("L' R"));
        expect(slice.timestamp, 5);
      });
    });

    group('mosse che non formano una coppia', () {
      for (final (first, second) in _notPairs) {
        test('$first poi $second restano due mosse sole', () async {
          await feed([(first, 0), (second, 10)]);
          await finish();

          expect(delivered(), ['$first@0', '$second@10']);
        });
      }
    });

    group('la finestra di 40 ms', () {
      test('40 ms bastano per la coppia', () async {
        await feed([('R', 0), ("L'", 40)]);

        expect(delivered(), ["M@0(R L')"]);
      });

      test('41 ms non bastano', () async {
        await feed([('R', 0), ("L'", 41)]);
        await finish();

        expect(delivered(), ['R@0', "L'@41"]);
      });

      test('a 47 ms, il minimo tra gesti diversi, non bastano', () async {
        await feed([('R', 0), ("L'", 47)]);
        await finish();

        expect(delivered(), ['R@0', "L'@47"]);
      });

      test('due mosse allo stesso istante formano la coppia', () async {
        await feed([('U', 7), ("D'", 7)]);

        expect(delivered(), ["E@7(U D')"]);
      });

      test('una finestra più corta si applica agli istanti', () async {
        await pairer.dispose();
        pairer = SliceMovePairer(
          source.stream,
          window: const Duration(milliseconds: 20),
        );
        received = collect(pairer.moves);

        await feed([('R', 0), ("L'", 25), ('U', 1000), ("D'", 1020)]);
        await finish();

        expect(delivered(), ['R@0', "L'@25", "E@1000(U D')"]);
      });

      test('la finestra deve essere positiva', () {
        expect(
          () => SliceMovePairer(source.stream, window: Duration.zero),
          throwsAssertionError,
        );
      });
    });

    group("l'attesa della prima mossa", () {
      test('una mossa sola non si consegna subito', () async {
        await feed([('R', 0)]);

        expect(delivered(), isEmpty);
      });

      test("una mossa sola si consegna alla fine dell'attesa", () async {
        await feed([('R', 0)]);
        await Future<void>.delayed(_expiry);

        expect(delivered(), ['R@0']);
      });

      test('una mossa che non si accoppia libera la precedente', () async {
        await feed([('R', 0), ('U', 100)]);

        expect(delivered(), ['R@0']);

        await Future<void>.delayed(_expiry);

        expect(delivered(), ['R@0', 'U@100']);
      });

      test('una coppia divisa in due notifiche si riconosce', () async {
        source.add(_at('R', 0));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        source.add(_at("L'", 11));
        await settle();

        expect(delivered(), ["M@0(R L')"]);
      });

      test("una seconda mossa dopo l'attesa non si accoppia", () async {
        source.add(_at('R', 0));
        await Future<void>.delayed(_expiry);
        source.add(_at("L'", 11));
        await Future<void>.delayed(_expiry);

        expect(delivered(), ['R@0', "L'@11"]);
      });

      test('dopo una coppia non resta niente in attesa', () async {
        await feed([('R', 0), ("L'", 11)]);
        await Future<void>.delayed(_expiry);

        expect(delivered(), ["M@0(R L')"]);
      });
    });

    group('sequenze', () {
      test("la sexy move resta quattro mosse sole, nell'ordine", () async {
        await feed([('R', 0), ('U', 111), ("R'", 222), ("U'", 333)]);
        await finish();

        expect(delivered(), ['R@0', 'U@111', "R'@222", "U'@333"]);
      });

      test('una mossa appartiene a una sola coppia', () async {
        await feed([('R', 0), ("L'", 10), ('R', 20)]);
        await finish();

        expect(delivered(), ["M@0(R L')", 'R@20']);
      });

      test('due coppie di fila formano due mosse', () async {
        await feed([('R', 0), ("L'", 10), ('L', 20), ("R'", 30)]);

        expect(delivered(), ["M@0(R L')", "M'@20(L R')"]);
      });

      test("M2 registrata (R' L L R') dà due M'", () async {
        await feed([("R'", 0), ('L', 11), ('L', 70), ("R'", 82)]);

        expect(delivered(), ["M'@0(R' L)", "M'@70(L R')"]);
      });

      test("E2 registrata (D' U D' U) dà due E", () async {
        await feed([("D'", 0), ('U', 10), ("D'", 98), ('U', 108)]);

        expect(delivered(), ["E@0(D' U)", "E@98(D' U)"]);
      });

      test("S2 registrata (F' B F' B) dà due S", () async {
        await feed([("F'", 0), ('B', 13), ("F'", 410), ('B', 423)]);

        expect(delivered(), ["S@0(F' B)", "S@410(F' B)"]);
      });

      test('quattro M di fila e veloci', () async {
        await feed([
          ('R', 0),
          ("L'", 11),
          ('R', 90),
          ("L'", 101),
          ('L', 180),
          ("R'", 191),
          ('L', 270),
          ("R'", 281),
        ]);

        expect(delivered(), [
          "M@0(R L')",
          "M@90(R L')",
          "M'@180(L R')",
          "M'@270(L R')",
        ]);
      });

      test('un registro di 26 gesti si divide nei gesti voluti', () async {
        await feed(_gestureLog);
        await finish();

        expect(delivered(), _gestureLogExpected);
      });
    });

    group('fine e errori', () {
      test('quando il flusso finisce consegna la mossa in attesa', () async {
        var done = false;
        pairer.moves.listen(null, onDone: () => done = true);

        await feed([('R', 0)]);
        await finish();

        expect(delivered(), ['R@0']);
        expect(done, isTrue);
      });

      test('dispose non consegna la mossa in attesa', () async {
        await feed([('R', 0)]);

        await pairer.dispose();
        await Future<void>.delayed(_expiry);

        expect(delivered(), isEmpty);
      });

      test('dispose smette di ascoltare il flusso di partenza', () async {
        expect(source.hasListener, isTrue);

        await pairer.dispose();

        expect(source.hasListener, isFalse);
      });

      test('gli errori del flusso di partenza si inoltrano', () async {
        final other = StreamController<TimedMove>.broadcast();
        final isolated = SliceMovePairer(other.stream);
        final errors = <Object>[];
        isolated.moves.listen((_) {}, onError: errors.add);

        other.addError(StateError('cubo disconnesso'));
        await settle();
        await isolated.dispose();
        await other.close();

        expect(errors, hasLength(1));
        expect(errors.single, isA<StateError>());
      });
    });
  });
}
