import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';

void main() {
  group('LetterFace', () {
    test('le sei facce hanno le 24 lettere di Speffz in ordine', () {
      final all = [for (final face in LetterFace.values) ...face.letters];

      expect(all, LetterScheme.speffz.letters);
    });

    test("le facce sono nell'ordine U, L, F, R, B, D", () {
      expect(
        [for (final face in LetterFace.values) face.name],
        ['up', 'left', 'front', 'right', 'back', 'down'],
      );
    });

    test('ogni faccia ha quattro lettere', () {
      for (final face in LetterFace.values) {
        expect(face.letters, hasLength(4), reason: face.name);
      }
    });

    test('le lettere delle facce note', () {
      expect(LetterFace.up.letters, ['A', 'B', 'C', 'D']);
      expect(LetterFace.left.letters, ['E', 'F', 'G', 'H']);
      expect(LetterFace.down.letters, ['U', 'V', 'W', 'X']);
    });

    test('la faccia di una lettera', () {
      expect(LetterFace.of('A'), LetterFace.up);
      expect(LetterFace.of('D'), LetterFace.up);
      expect(LetterFace.of('E'), LetterFace.left);
      expect(LetterFace.of('L'), LetterFace.front);
      expect(LetterFace.of('M'), LetterFace.right);
      expect(LetterFace.of('T'), LetterFace.back);
      expect(LetterFace.of('U'), LetterFace.down);
      expect(LetterFace.of('X'), LetterFace.down);
    });

    test('ogni lettera sta nella faccia che le corrisponde', () {
      for (final letter in LetterScheme.speffz.letters) {
        expect(LetterFace.of(letter).letters, contains(letter));
      }
    });

    test('una lettera che non è di Speffz lancia ArgumentError', () {
      for (final text in ['Y', 'a', '', 'AB', '1']) {
        expect(() => LetterFace.of(text), throwsArgumentError, reason: text);
      }
    });
  });

  group('LetterPair: creazione', () {
    test('ha la prima e la seconda lettera', () {
      final pair = LetterPair('W', 'F');

      expect(pair.first, 'W');
      expect(pair.second, 'F');
    });

    test("si scrive con le due lettere una dopo l'altra", () {
      expect(LetterPair('W', 'F').toString(), 'WF');
    });

    test('le facce delle due lettere', () {
      final pair = LetterPair('W', 'F');

      expect(pair.firstFace, LetterFace.down);
      expect(pair.secondFace, LetterFace.left);
    });

    test('la stessa lettera due volte è ammessa', () {
      final pair = LetterPair('A', 'A');

      expect(pair.toString(), 'AA');
      expect(pair.firstFace, pair.secondFace);
    });

    test('una lettera che non è di Speffz lancia ArgumentError', () {
      expect(() => LetterPair('Y', 'A'), throwsArgumentError);
      expect(() => LetterPair('A', 'a'), throwsArgumentError);
      expect(() => LetterPair('', 'A'), throwsArgumentError);
      expect(() => LetterPair('AB', 'A'), throwsArgumentError);
    });
  });

  group('LetterPair.parse', () {
    test('legge due lettere di Speffz', () {
      expect(LetterPair.parse('WF'), LetterPair('W', 'F'));
      expect(LetterPair.parse('AA'), LetterPair('A', 'A'));
    });

    test('un testo che non è una coppia lancia FormatException', () {
      for (final text in ['', 'W', 'WFA', 'wf', 'W F', 'YA', 'AY', '12']) {
        expect(
          () => LetterPair.parse(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });

    test("toString e parse sono uno l'inverso dell'altro", () {
      for (final pair in LetterPair.all) {
        expect(LetterPair.parse(pair.toString()), pair);
      }
    });
  });

  group('LetterPair: uguaglianza', () {
    test('due coppie con le stesse lettere sono uguali', () {
      expect(LetterPair('W', 'F'), LetterPair('W', 'F'));
      expect(LetterPair('W', 'F').hashCode, LetterPair('W', 'F').hashCode);
    });

    test("l'ordine conta: WF e FW sono diverse", () {
      expect(LetterPair('W', 'F'), isNot(LetterPair('F', 'W')));
    });

    test('cambiare una lettera dà una coppia diversa', () {
      expect(LetterPair('W', 'F'), isNot(LetterPair('W', 'G')));
      expect(LetterPair('W', 'F'), isNot(LetterPair('V', 'F')));
    });
  });

  group('LetterPair.all', () {
    test('sono 576, tutte diverse', () {
      expect(LetterPair.count, 576);
      expect(LetterPair.all, hasLength(576));
      expect(LetterPair.all.toSet(), hasLength(576));
    });

    test("sono nell'ordine di Speffz, per prima e poi per seconda", () {
      expect(LetterPair.all.first, LetterPair('A', 'A'));
      expect(LetterPair.all[1], LetterPair('A', 'B'));
      expect(LetterPair.all[23], LetterPair('A', 'X'));
      expect(LetterPair.all[24], LetterPair('B', 'A'));
      expect(LetterPair.all.last, LetterPair('X', 'X'));
    });

    test('la lista non si può modificare', () {
      expect(
        () => LetterPair.all.add(LetterPair('A', 'A')),
        throwsUnsupportedError,
      );
    });
  });
}
