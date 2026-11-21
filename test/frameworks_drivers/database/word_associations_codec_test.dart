import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/database/word_associations_codec.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');
final _ab = LetterPair('A', 'B');

/// Tre associazioni in ordine di coppia: AB, EF e WF.
WordAssociations _small() =>
    WordAssociations({_wf: 'Wi-Fi', _ab: 'Albero', _ef: 'Elefante'});

/// Il testo che [WordAssociationsCodec.encode] dà per [_small].
const _smallText = 'AB: Albero\nEF: Elefante\nWF: Wi-Fi';

void main() {
  group('WordAssociationsCodec.encode', () {
    test('senza coppie compilate è il testo vuoto', () {
      expect(WordAssociationsCodec.encode(WordAssociations.empty), '');
    });

    test("scrive una riga per coppia, nell'ordine delle coppie", () {
      expect(WordAssociationsCodec.encode(_small()), _smallText);
    });

    test('la parola si scrive dopo i due punti e uno spazio', () {
      final text = WordAssociationsCodec.encode(
        WordAssociations({_wf: 'Wi-Fi'}),
      );

      expect(text, 'WF: Wi-Fi');
    });

    test("una parola con i due punti si scrive com'è", () {
      final text = WordAssociationsCodec.encode(
        WordAssociations({_wf: 'a: b'}),
      );

      expect(text, 'WF: a: b');
    });
  });

  group('WordAssociationsCodec.decode', () {
    test('rilegge il testo scritto', () {
      expect(WordAssociationsCodec.decode(_smallText), _small());
    });

    test('il testo vuoto dà nessuna coppia', () {
      expect(WordAssociationsCodec.decode(''), WordAssociations.empty);
      expect(WordAssociationsCodec.decode('\n  \n'), WordAssociations.empty);
    });

    test('una parola con i due punti torna uguale', () {
      final decoded = WordAssociationsCodec.decode('WF: a: b');

      expect(decoded.wordOf(_wf), 'a: b');
    });

    test('ignora righe vuote, spazi in più e ritorno a capo di Windows', () {
      final decoded = WordAssociationsCodec.decode(
        '  WF :  Wi-Fi  \r\n\r\nEF: Elefante\r\n',
      );

      expect(decoded, WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'}));
    });

    test('le righe possono essere in qualunque ordine', () {
      final decoded = WordAssociationsCodec.decode('WF: Wi-Fi\nAB: Albero');

      expect(decoded, WordAssociations({_wf: 'Wi-Fi', _ab: 'Albero'}));
    });

    test('una parola di 40 caratteri è ammessa', () {
      final decoded = WordAssociationsCodec.decode('WF: ${'a' * 40}');

      expect(decoded.wordOf(_wf), hasLength(40));
    });

    test('gli spazi interni si riducono a uno', () {
      final decoded = WordAssociationsCodec.decode('WF: Wi   Fi');

      expect(decoded.wordOf(_wf), 'Wi Fi');
    });
  });

  group('WordAssociationsCodec: rilettura dei dati rovinati', () {
    void expectRejected(String text) {
      expect(
        () => WordAssociationsCodec.decode(text),
        throwsFormatException,
        reason: text,
      );
    }

    test('una riga senza i due punti', () {
      expectRejected('WF Wi-Fi');
    });

    test('una coppia che non è di due lettere di Speffz', () {
      expectRejected('W: Wi-Fi');
      expectRejected('WFA: Wi-Fi');
      expectRejected('wf: Wi-Fi');
      expectRejected('W F: Wi-Fi');
      expectRejected('YA: Wi-Fi');
    });

    test('una riga senza la coppia', () {
      expectRejected(': Wi-Fi');
    });

    test('una parola vuota', () {
      expectRejected('WF:');
      expectRejected('WF:    ');
    });

    test('una parola di 41 caratteri', () {
      expectRejected('WF: ${'a' * 41}');
    });

    test('una coppia ripetuta', () {
      expectRejected('WF: Wi-Fi\nWF: Wifi');
    });

    test('una riga rovinata tra righe buone', () {
      expectRejected('AB: Albero\nrovinata\nEF: Elefante');
    });
  });

  group('WordAssociationsCodec: scrittura e rilettura', () {
    test('le associazioni tornano uguali', () {
      final text = WordAssociationsCodec.encode(_small());

      expect(WordAssociationsCodec.decode(text), _small());
    });

    test('tutte le 576 coppie tornano uguali', () {
      final all = WordAssociations({
        for (final pair in LetterPair.all) pair: 'parola $pair',
      });

      final text = WordAssociationsCodec.encode(all);

      expect(text.split('\n'), hasLength(576));
      expect(WordAssociationsCodec.decode(text), all);
    });

    test('accenti e trattini tornano uguali', () {
      final words = WordAssociations({_wf: 'Più città - Wi-Fi'});

      final text = WordAssociationsCodec.encode(words);

      expect(WordAssociationsCodec.decode(text), words);
    });
  });
}
