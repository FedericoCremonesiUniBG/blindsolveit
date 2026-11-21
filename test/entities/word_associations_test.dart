import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');
final _aa = LetterPair('A', 'A');
final _ab = LetterPair('A', 'B');
final _fw = LetterPair('F', 'W');

/// Una parola di [length] caratteri.
String _word(int length) => 'a' * length;

void main() {
  group('WordAssociations: creazione', () {
    test('senza coppie non ha niente di compilato', () {
      final empty = WordAssociations();

      expect(empty.filledCount, 0);
      expect(empty.missingCount, 576);
      expect(empty.filledPairs, isEmpty);
      expect(empty.wordOf(_wf), isNull);
      expect(empty.isFilled(_wf), isFalse);
    });

    test('empty è senza coppie', () {
      expect(WordAssociations.empty, WordAssociations());
      expect(WordAssociations.empty.filledCount, 0);
    });

    test('ricorda la parola di ogni coppia data', () {
      final associations = WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'});

      expect(associations.wordOf(_wf), 'Wi-Fi');
      expect(associations.wordOf(_ef), 'Elefante');
      expect(associations.isFilled(_wf), isTrue);
      expect(associations.isFilled(_fw), isFalse);
    });

    test('conta le coppie compilate e quelle mancanti', () {
      final associations = WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'});

      expect(associations.filledCount, 2);
      expect(associations.missingCount, 574);
    });

    test('la mappa data è copiata', () {
      final words = {_wf: 'Wi-Fi'};
      final associations = WordAssociations(words);

      words[_ef] = 'Elefante';
      words[_wf] = 'altro';

      expect(associations.filledCount, 1);
      expect(associations.wordOf(_wf), 'Wi-Fi');
    });

    test('due coppie possono avere la stessa parola', () {
      final associations = WordAssociations({_wf: 'Wi-Fi', _ef: 'Wi-Fi'});

      expect(associations.filledCount, 2);
    });

    test('una parola può avere più parole, trattini e accenti', () {
      final associations = WordAssociations({_wf: 'Più città: Wi-Fi'});

      expect(associations.wordOf(_wf), 'Più città: Wi-Fi');
    });

    test('una parola di 40 caratteri è ammessa', () {
      final associations = WordAssociations({_wf: _word(40)});

      expect(associations.wordOf(_wf), hasLength(40));
    });

    test('una parola di 41 caratteri lancia ArgumentError', () {
      expect(() => WordAssociations({_wf: _word(41)}), throwsArgumentError);
    });

    test('una parola vuota lancia ArgumentError', () {
      expect(() => WordAssociations({_wf: ''}), throwsArgumentError);
    });

    test('una parola non normale lancia ArgumentError', () {
      expect(() => WordAssociations({_wf: ' Wi-Fi'}), throwsArgumentError);
      expect(() => WordAssociations({_wf: 'Wi-Fi '}), throwsArgumentError);
      expect(() => WordAssociations({_wf: 'Wi  Fi'}), throwsArgumentError);
      expect(() => WordAssociations({_wf: 'Wi\nFi'}), throwsArgumentError);
    });

    test('il limite è di 40 caratteri', () {
      expect(WordAssociations.maxWordLength, 40);
    });
  });

  group('WordAssociations.normalize', () {
    test('toglie gli spazi in testa e in coda', () {
      expect(WordAssociations.normalize('  Wi-Fi  '), 'Wi-Fi');
    });

    test('riduce gli spazi interni a uno solo', () {
      expect(WordAssociations.normalize('due   parole'), 'due parole');
    });

    test('un a capo o una tabulazione valgono come uno spazio', () {
      expect(WordAssociations.normalize('a\n b'), 'a b');
      expect(WordAssociations.normalize('a\tb'), 'a b');
    });

    test('un testo di soli spazi dà la stringa vuota', () {
      expect(WordAssociations.normalize('   '), '');
      expect(WordAssociations.normalize(''), '');
    });

    test('un testo già normale non cambia', () {
      expect(WordAssociations.normalize('Wi-Fi'), 'Wi-Fi');
    });
  });

  group('WordAssociations.filledPairs', () {
    test("sono nell'ordine delle coppie, non in quello di inserimento", () {
      final associations = WordAssociations({_fw: 'a', _ab: 'b', _aa: 'c'});

      expect(associations.filledPairs, [_aa, _ab, _fw]);
    });
  });

  group('WordAssociations.replaced', () {
    test('aggiunge una coppia', () {
      final associations = WordAssociations.empty.replaced(_wf, 'Wi-Fi');

      expect(associations.wordOf(_wf), 'Wi-Fi');
      expect(associations.filledCount, 1);
    });

    test('sostituisce la parola di una coppia', () {
      final associations = WordAssociations({_wf: 'Wi-Fi'})
          .replaced(_wf, 'Wifi');

      expect(associations.wordOf(_wf), 'Wifi');
      expect(associations.filledCount, 1);
    });

    test('non cambia le associazioni di partenza', () {
      final start = WordAssociations({_wf: 'Wi-Fi'});

      start.replaced(_wf, 'Wifi');
      start.replaced(_ef, 'Elefante');

      expect(start.wordOf(_wf), 'Wi-Fi');
      expect(start.filledCount, 1);
    });

    test('lascia le altre coppie come sono', () {
      final associations = WordAssociations({_wf: 'Wi-Fi'})
          .replaced(_ef, 'Elefante');

      expect(associations.wordOf(_wf), 'Wi-Fi');
      expect(associations.wordOf(_ef), 'Elefante');
    });

    test('scrive la parola nella forma normale', () {
      final associations = WordAssociations.empty.replaced(_wf, '  Wi   Fi ');

      expect(associations.wordOf(_wf), 'Wi Fi');
    });

    test('una parola vuota toglie la coppia', () {
      final associations = WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'})
          .replaced(_wf, '   ');

      expect(associations.isFilled(_wf), isFalse);
      expect(associations.wordOf(_ef), 'Elefante');
    });

    test('una parola di 41 caratteri lancia ArgumentError', () {
      expect(
        () => WordAssociations.empty.replaced(_wf, _word(41)),
        throwsArgumentError,
      );
    });

    test('una parola di 40 caratteri dopo la normalizzazione è ammessa', () {
      final associations = WordAssociations.empty.replaced(
        _wf,
        '  ${_word(40)}  ',
      );

      expect(associations.wordOf(_wf), _word(40));
    });
  });

  group('WordAssociations.removed', () {
    test('toglie la parola della coppia', () {
      final associations = WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'})
          .removed(_wf);

      expect(associations.isFilled(_wf), isFalse);
      expect(associations.filledCount, 1);
    });

    test("una coppia non compilata lascia tutto com'era", () {
      final start = WordAssociations({_wf: 'Wi-Fi'});

      expect(start.removed(_ef), same(start));
    });
  });

  group('WordAssociations: uguaglianza', () {
    test('a parità di coppie e parole sono uguali, in qualunque ordine', () {
      final first = WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'});
      final second = WordAssociations({_ef: 'Elefante', _wf: 'Wi-Fi'});

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('una parola diversa dà associazioni diverse', () {
      expect(
        WordAssociations({_wf: 'Wi-Fi'}),
        isNot(WordAssociations({_wf: 'Wifi'})),
      );
    });

    test('una coppia in più dà associazioni diverse', () {
      expect(
        WordAssociations({_wf: 'Wi-Fi'}),
        isNot(WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'})),
      );
    });

    test("la stessa parola su un'altra coppia dà associazioni diverse", () {
      expect(
        WordAssociations({_wf: 'Wi-Fi'}),
        isNot(WordAssociations({_fw: 'Wi-Fi'})),
      );
    });

    test('il conteggio è nella descrizione', () {
      expect(
        WordAssociations({_wf: 'Wi-Fi'}).toString(),
        'WordAssociations(1 su 576)',
      );
    });
  });
}
