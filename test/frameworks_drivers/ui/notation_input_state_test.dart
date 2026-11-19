import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';

/// Preme i tasti di [keys], nell'ordine, su uno stato nuovo.
NotationInputState _typed(List<NotationKey> keys) {
  final state = NotationInputState();
  keys.forEach(state.press);
  return state;
}

/// Vero se [notation] si legge e ha [count] mosse.
bool _readsAs(String notation, int count) {
  try {
    return WrittenMove.parseAll(notation).length == count;
  } on FormatException {
    return false;
  }
}

void main() {
  group('NotationKey', () {
    test("i tasti sono sedici, nell'ordine del piano", () {
      final labels = [for (final key in NotationKey.values) key.label];

      expect(labels, [
        'U',
        'D',
        'L',
        'R',
        'F',
        'B',
        'w',
        'M',
        'E',
        'S',
        'x',
        'y',
        'z',
        "'",
        '2',
        '3',
      ]);
    });

    test('cominciano una mossa le facce, gli strati e le rotazioni', () {
      final starting = [
        for (final key in NotationKey.values)
          if (key.startsMove) key.label,
      ];

      expect(starting, [
        'U',
        'D',
        'L',
        'R',
        'F',
        'B',
        'M',
        'E',
        'S',
        'x',
        'y',
        'z',
      ]);
    });
  });

  group('NotationInputState: scrittura', () {
    test('parte vuoto', () {
      final state = NotationInputState();

      expect(state.text, '');
      expect(state.isEmpty, isTrue);
      expect(state.moves, isEmpty);
    });

    test('una faccia dà una mossa', () {
      final state = _typed([NotationKey.up]);

      expect(state.text, 'U');
      expect(state.isEmpty, isFalse);
    });

    test("lo spazio tra una mossa e l'altra si aggiunge da solo", () {
      final state = _typed([
        NotationKey.right,
        NotationKey.up,
        NotationKey.right,
        NotationKey.prime,
        NotationKey.up,
        NotationKey.prime,
      ]);

      expect(state.text, "R U R' U'");
    });

    test('i segni cambiano la mossa appena scritta', () {
      final state = _typed([
        NotationKey.right,
        NotationKey.twice,
        NotationKey.prime,
      ]);

      expect(state.text, "R2'");
    });

    test('la w dopo una faccia dà una mossa wide, che prende i segni', () {
      final state = _typed([
        NotationKey.up,
        NotationKey.wide,
        NotationKey.twice,
      ]);

      expect(state.text, 'Uw2');
    });

    test('gli strati centrali e le rotazioni prendono i segni', () {
      final state = _typed([
        NotationKey.middle,
        NotationKey.prime,
        NotationKey.axisX,
        NotationKey.twice,
        NotationKey.axisZ,
      ]);

      expect(state.text, "M' x2 z");
    });

    test('le mosse si leggono dal testo', () {
      final state = _typed([
        NotationKey.up,
        NotationKey.wide,
        NotationKey.prime,
        NotationKey.middle,
      ]);

      expect(state.moves, [
        const WideMove(Face.up, Turn.counterclockwise),
        const SliceMove(Slice.middle, Turn.clockwise),
      ]);
    });

    test('ogni tasto che cambia il testo avvisa chi ascolta', () {
      final state = NotationInputState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state
        ..press(NotationKey.right)
        ..press(NotationKey.prime)
        ..press(NotationKey.up)
        ..backspace()
        ..clear();

      expect(notifications, 5);
    });
  });

  group('NotationInputState: tasti attivi', () {
    test('senza mosse nessun segno è attivo, le mosse nuove sì', () {
      final state = NotationInputState();

      for (final key in NotationKey.values) {
        expect(state.canPress(key), key.startsMove, reason: key.label);
      }
    });

    test('dopo una faccia sono attivi la w e tutti i segni', () {
      final state = _typed([NotationKey.right]);

      expect(state.canPress(NotationKey.wide), isTrue);
      expect(state.canPress(NotationKey.prime), isTrue);
      expect(state.canPress(NotationKey.twice), isTrue);
      expect(state.canPress(NotationKey.thrice), isTrue);
    });

    test("dopo l'apostrofo nessun segno è attivo", () {
      final state = _typed([NotationKey.right, NotationKey.prime]);

      expect(state.canPress(NotationKey.wide), isFalse);
      expect(state.canPress(NotationKey.prime), isFalse);
      expect(state.canPress(NotationKey.twice), isFalse);
      expect(state.canPress(NotationKey.thrice), isFalse);
    });

    test("dopo il 2 resta attivo solo l'apostrofo", () {
      final state = _typed([NotationKey.right, NotationKey.twice]);

      expect(state.canPress(NotationKey.prime), isTrue);
      expect(state.canPress(NotationKey.twice), isFalse);
      expect(state.canPress(NotationKey.thrice), isFalse);
      expect(state.canPress(NotationKey.wide), isFalse);
    });

    test('la w non segue una mossa wide, uno strato o una rotazione', () {
      for (final keys in [
        [NotationKey.right, NotationKey.wide],
        [NotationKey.middle],
        [NotationKey.equator],
        [NotationKey.standing],
        [NotationKey.axisX],
        [NotationKey.axisY],
        [NotationKey.axisZ],
      ]) {
        final state = _typed(keys);

        expect(state.canPress(NotationKey.wide), isFalse, reason: state.text);
      }
    });

    test('un tasto spento non cambia niente e non avvisa', () {
      final state = _typed([NotationKey.right, NotationKey.prime]);
      var notifications = 0;
      state.addListener(() => notifications++);

      state
        ..press(NotationKey.prime)
        ..press(NotationKey.twice)
        ..press(NotationKey.wide);

      expect(state.text, "R'");
      expect(notifications, 0);
    });

    test('un tasto è attivo se e solo se il testo resta valido', () {
      // Per ogni testo che la tastiera sa scrivere, fino a tre tasti,
      // un segno o la w sono attivi esattamente quando, aggiunti in fondo
      // senza spazio, danno ancora una sola mossa nell'ultima posizione. Le
      // mosse nuove sono attive sempre e il testo resta leggibile.
      var checked = 0;
      void walk(List<NotationKey> path) {
        final state = _typed(path);
        final count = state.moves.length;
        for (final key in NotationKey.values) {
          if (key.startsMove) {
            expect(state.canPress(key), isTrue);
            continue;
          }
          final valid = _readsAs('${state.text}${key.label}', count);
          expect(state.canPress(key), valid, reason: '${state.text} + $key');
        }
        checked++;
        if (path.length == 3) {
          return;
        }
        for (final key in NotationKey.values) {
          if (state.canPress(key)) {
            walk([...path, key]);
          }
        }
      }

      walk(const []);

      // 2977 testi: il numero dato da un modello indipendente delle regole.
      expect(checked, 2977);
    });
  });

  group('NotationInputState: cancellazione', () {
    test('backspace toglie un segno alla volta, poi la mossa', () {
      final state = _typed([
        NotationKey.up,
        NotationKey.right,
        NotationKey.twice,
        NotationKey.prime,
      ]);

      state.backspace();
      expect(state.text, 'U R2');

      state.backspace();
      expect(state.text, 'U R');

      state.backspace();
      expect(state.text, 'U');

      state.backspace();
      expect(state.text, '');
    });

    test('backspace toglie la w di una mossa wide', () {
      final state = _typed([NotationKey.up, NotationKey.wide]);

      state.backspace();

      expect(state.text, 'U');
    });

    test('backspace senza mosse non fa niente e non avvisa', () {
      final state = NotationInputState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.backspace();

      expect(state.text, '');
      expect(notifications, 0);
    });

    test('clear toglie tutte le mosse', () {
      final state = _typed([NotationKey.right, NotationKey.up]);

      state.clear();

      expect(state.text, '');
      expect(state.isEmpty, isTrue);
    });

    test('clear senza mosse non avvisa', () {
      final state = NotationInputState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.clear();

      expect(notifications, 0);
    });

    test('dopo una cancellazione i tasti attivi sono quelli giusti', () {
      final state = _typed([NotationKey.right, NotationKey.prime]);
      expect(state.canPress(NotationKey.twice), isFalse);

      state.backspace();

      expect(state.text, 'R');
      expect(state.canPress(NotationKey.twice), isTrue);
    });
  });

  group('NotationInputState: testo che arriva da fuori', () {
    test('si parte da una notazione', () {
      final state = NotationInputState("R U R' U'");

      expect(state.text, "R U R' U'");
      expect(state.moves, WrittenMove.parseAll("R U R' U'"));
    });

    test('spazi e a capo in più diventano uno spazio solo', () {
      final state = NotationInputState("  R   U\nR' ");

      expect(state.text, "R U R'");
    });

    test('le mosse restano come sono scritte', () {
      final state = NotationInputState('u R3 Rw2');

      expect(state.text, 'u R3 Rw2');
    });

    test('la tastiera continua dal testo iniziale', () {
      final state = NotationInputState('R U')..press(NotationKey.prime);

      expect(state.text, "R U'");
    });

    test('una mossa non valida lancia FormatException con la posizione', () {
      expect(
        () => NotationInputState("R U Q' F"),
        throwsA(isA<FormatException>().having((e) => e.offset, 'offset', 4)),
      );
    });

    test('replace sostituisce il testo e avvisa', () {
      final state = _typed([NotationKey.right]);
      var notifications = 0;
      state.addListener(() => notifications++);

      state.replace("Uw R U R' U' Uw'");

      expect(state.text, "Uw R U R' U' Uw'");
      expect(notifications, 1);
    });

    test('replace con lo stesso testo non avvisa', () {
      final state = NotationInputState('R U');
      var notifications = 0;
      state.addListener(() => notifications++);

      state.replace(' R   U ');

      expect(notifications, 0);
    });

    test('replace con una mossa non valida non cambia niente', () {
      final state = NotationInputState('R U');
      var notifications = 0;
      state.addListener(() => notifications++);

      expect(() => state.replace('R Q'), throwsFormatException);

      expect(state.text, 'R U');
      expect(notifications, 0);
    });
  });
}
