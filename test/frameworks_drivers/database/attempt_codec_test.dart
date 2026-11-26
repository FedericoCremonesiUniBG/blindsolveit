import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/database/attempt_codec.dart';

import '../../fixtures/move_text.dart';

/// Le 18 mosse di faccia: ogni faccia con ognuno dei tre giri.
List<Move> _allMoves() => [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

void main() {
  group('metodo', () {
    test('Old Pochmann si scrive old_pochmann', () {
      expect(AttemptCodec.encodeMethod(Method.oldPochmann), 'old_pochmann');
    });

    test('old_pochmann si legge come Old Pochmann', () {
      final method = AttemptCodec.decodeMethod('old_pochmann');

      expect(method, same(Method.oldPochmann));
    });

    test('un metodo che il formato non conosce non si scrive', () {
      final other = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );

      expect(() => AttemptCodec.encodeMethod(other), throwsArgumentError);
    });

    test('un testo che non è una chiave di metodo non si legge', () {
      // Il nome mostrato all'utente non è la chiave: può cambiare con la
      // lingua o con una correzione del testo, la chiave no.
      for (final text in ['', 'Old Pochmann', 'OLD_POCHMANN', 'altro']) {
        expect(
          () => AttemptCodec.decodeMethod(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });

  group('schema di lettere', () {
    test('Speffz si scrive speffz', () {
      expect(AttemptCodec.encodeScheme(LetterScheme.speffz), 'speffz');
    });

    test('speffz si legge come Speffz', () {
      expect(AttemptCodec.decodeScheme('speffz'), same(LetterScheme.speffz));
    });

    test('un testo che non è una chiave di schema non si legge', () {
      for (final text in ['', 'Speffz', 'SPEFFZ', 'altro']) {
        expect(
          () => AttemptCodec.decodeScheme(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });

  group('orientazione', () {
    test('lo standard, bianco in alto e verde davanti, è U-F', () {
      expect(AttemptCodec.encodeOrientation(Orientation.standard), 'U-F');
    });

    test('giallo in alto e verde davanti (z2) è D-F', () {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );

      expect(AttemptCodec.encodeOrientation(yellowTop), 'D-F');
    });

    test('le 24 orientazioni hanno 24 testi diversi', () {
      final texts = {
        for (final orientation in Orientation.all)
          AttemptCodec.encodeOrientation(orientation),
      };

      expect(texts, hasLength(24));
    });

    test('ogni orientazione scritta si rilegge uguale', () {
      for (final orientation in Orientation.all) {
        final text = AttemptCodec.encodeOrientation(orientation);

        expect(AttemptCodec.decodeOrientation(text), orientation, reason: text);
      }
    });

    test('il testo alto-davanti dà l\'orientazione con quelle facce', () {
      expect(
        AttemptCodec.decodeOrientation('B-U'),
        Orientation.fromTopAndFront(top: Face.back, front: Face.up),
      );
    });

    test('un testo che non indica due facce adiacenti non si legge', () {
      const invalid = [
        '',
        'U',
        'UF',
        'U-',
        '-F',
        'X-F',
        'u-f',
        'U - F',
        'U-F-R',
        'U-U',
        'U-D',
        'D-U',
      ];
      for (final text in invalid) {
        expect(
          () => AttemptCodec.decodeOrientation(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });

  group('mosse', () {
    test('una mossa si scrive con la lettera della faccia e il suo giro', () {
      const clockwise = Move(Face.right, Turn.clockwise);
      const half = Move(Face.up, Turn.half);
      const counterclockwise = Move(Face.front, Turn.counterclockwise);

      expect(AttemptCodec.encodeMove(clockwise), 'R');
      expect(AttemptCodec.encodeMove(half), 'U2');
      expect(AttemptCodec.encodeMove(counterclockwise), "F'");
    });

    test('le 18 mosse hanno 18 testi diversi', () {
      final texts = {
        for (final move in _allMoves()) AttemptCodec.encodeMove(move),
      };

      expect(texts, hasLength(18));
    });

    test('ogni mossa scritta si rilegge uguale', () {
      for (final move in _allMoves()) {
        final text = AttemptCodec.encodeMove(move);

        expect(AttemptCodec.decodeMove(text), move, reason: text);
      }
    });

    test('un testo che non è una mossa di faccia non si legge', () {
      const invalid = ['', 'X', 'R3', "R2'", 'Rw', 'r', 'M', ' R', 'R '];
      for (final text in invalid) {
        expect(
          () => AttemptCodec.decodeMove(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });

    test('una sequenza si scrive con le mosse separate da uno spazio', () {
      expect(AttemptCodec.encodeMoves(readMoves("R U' F2")), "R U' F2");
    });

    test('la sequenza vuota si scrive come testo vuoto e si rilegge vuota', () {
      expect(AttemptCodec.encodeMoves(const []), '');
      expect(AttemptCodec.decodeMoves(''), isEmpty);
    });

    test('uno scramble si rilegge uguale', () {
      final scramble = readMoves(scrambleNotation);

      final text = AttemptCodec.encodeMoves(scramble);

      expect(text, scrambleNotation);
      expect(AttemptCodec.decodeMoves(text), scramble);
    });

    test('una sequenza con spazi di troppo o mosse errate non si legge', () {
      for (final text in ['R U X', 'R  U', ' R U', 'R U ']) {
        expect(
          () => AttemptCodec.decodeMoves(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });

  group('causa scelta dall\'utente', () {
    test('si scrive con il nome del valore', () {
      expect(AttemptCodec.encodeCause(ErrorCause.memo), 'memo');
      expect(AttemptCodec.encodeCause(ErrorCause.parityError), 'parityError');
      expect(
        AttemptCodec.encodeCause(ErrorCause.algorithmExecution),
        'algorithmExecution',
      );
    });

    test('ognuna delle sette cause si rilegge uguale', () {
      expect(ErrorCause.values, hasLength(7));
      for (final cause in ErrorCause.values) {
        final text = AttemptCodec.encodeCause(cause);

        expect(AttemptCodec.decodeCause(text), cause, reason: text);
      }
    });

    test('i testi delle cause sono tutti diversi', () {
      final texts = {
        for (final cause in ErrorCause.values) AttemptCodec.encodeCause(cause),
      };

      expect(texts, hasLength(ErrorCause.values.length));
    });

    test('un testo che non è il nome di una causa non si legge', () {
      const invalid = ['', 'Memo', 'recall ', 'setup', 'parity', 'plusTwo'];
      for (final text in invalid) {
        expect(
          () => AttemptCodec.decodeCause(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });

  group('cause scelte dall\'utente', () {
    test('senza cause il testo non c\'è', () {
      expect(AttemptCodec.encodeCauses(const {}), isNull);
    });

    test('una causa sola si scrive come il suo nome', () {
      expect(AttemptCodec.encodeCauses({ErrorCause.recall}), 'recall');
    });

    test('più cause si scrivono separate da una virgola', () {
      expect(
        AttemptCodec.encodeCauses({ErrorCause.recall, ErrorCause.memo}),
        'memo,recall',
      );
    });

    test('l\'ordine è quello dell\'enumerazione, non quello di scelta', () {
      final reversed = {for (final cause in ErrorCause.values.reversed) cause};

      expect(
        AttemptCodec.encodeCauses(reversed),
        ErrorCause.values.map(AttemptCodec.encodeCause).join(','),
      );
      expect(
        AttemptCodec.encodeCauses({ErrorCause.wrongSetup, ErrorCause.memo}),
        AttemptCodec.encodeCauses({ErrorCause.memo, ErrorCause.wrongSetup}),
      );
    });

    test('le sette cause insieme si rileggono uguali', () {
      final all = ErrorCause.values.toSet();
      final text = AttemptCodec.encodeCauses(all);

      expect(AttemptCodec.decodeCauses(text), all);
    });

    test('ogni insieme di cause si rilegge uguale', () {
      const values = ErrorCause.values;
      for (var mask = 1; mask < 1 << values.length; mask++) {
        final causes = {
          for (var i = 0; i < values.length; i++)
            if (mask & (1 << i) != 0) values[i],
        };
        final text = AttemptCodec.encodeCauses(causes);

        expect(AttemptCodec.decodeCauses(text), causes, reason: '$text');
      }
    });

    test('senza testo o con testo vuoto le cause non ci sono', () {
      expect(AttemptCodec.decodeCauses(null), isEmpty);
      expect(AttemptCodec.decodeCauses(''), isEmpty);
    });

    test('un nome solo, come lo scriveva la versione con una causa', () {
      expect(AttemptCodec.decodeCauses('parityError'), {
        ErrorCause.parityError,
      });
    });

    test('un nome sconosciuto, o una virgola in più, non si legge', () {
      const invalid = [
        'altra',
        'memo,altra',
        'memo,',
        ',memo',
        'memo,,recall',
        'memo, recall',
        'Memo',
      ];
      for (final text in invalid) {
        expect(
          () => AttemptCodec.decodeCauses(text),
          throwsFormatException,
          reason: '"$text"',
        );
      }
    });
  });
}
