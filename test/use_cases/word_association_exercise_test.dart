import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');
final _aa = LetterPair('A', 'A');
final _bb = LetterPair('B', 'B');

const _toWord = AssociationDirection.pairToWord;
const _toPair = AssociationDirection.wordToPair;

/// Associazioni di prova: tre coppie con tre parole diverse.
WordAssociations _three() =>
    WordAssociations({_aa: 'Ape', _ef: 'Elefante', _wf: 'Wi-Fi'});

/// Un esercizio che sceglie sempre la domanda in posizione [index].
WordAssociationExercise _exercise(
  WordAssociations associations,
  AssociationDirection direction, {
  int index = 0,
}) {
  return WordAssociationExercise(
    associations,
    direction: direction,
    nextInt: (max) => index % max,
  );
}

void main() {
  group('AssociationQuestion', () {
    test('serve almeno una coppia', () {
      expect(
        () => AssociationQuestion(direction: _toWord, word: 'Ape', pairs: []),
        throwsArgumentError,
      );
    });

    test('le coppie non si possono cambiare', () {
      final question = AssociationQuestion(
        direction: _toWord,
        word: 'Ape',
        pairs: [_aa],
      );

      expect(() => question.pairs.add(_bb), throwsUnsupportedError);
    });

    test('pair è la prima coppia', () {
      final question = AssociationQuestion(
        direction: _toPair,
        word: 'Ape',
        pairs: [_aa, _bb],
      );

      expect(question.pair, _aa);
    });

    test('due domande uguali sono uguali', () {
      final first = AssociationQuestion(
        direction: _toWord,
        word: 'Ape',
        pairs: [_aa],
      );
      final second = AssociationQuestion(
        direction: _toWord,
        word: 'Ape',
        pairs: [_aa],
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('verso, parola e coppie fanno la differenza', () {
      final question = AssociationQuestion(
        direction: _toWord,
        word: 'Ape',
        pairs: [_aa],
      );

      expect(
        question,
        isNot(
          AssociationQuestion(direction: _toPair, word: 'Ape', pairs: [_aa]),
        ),
      );
      expect(
        question,
        isNot(
          AssociationQuestion(direction: _toWord, word: 'Api', pairs: [_aa]),
        ),
      );
      expect(
        question,
        isNot(
          AssociationQuestion(direction: _toWord, word: 'Ape', pairs: [_bb]),
        ),
      );
      expect(
        question,
        isNot(
          AssociationQuestion(
            direction: _toWord,
            word: 'Ape',
            pairs: [_aa, _bb],
          ),
        ),
      );
    });

    test('toString dice verso, parola e coppie', () {
      final question = AssociationQuestion(
        direction: _toWord,
        word: 'Ape',
        pairs: [_aa],
      );

      expect(question.toString(), contains('pairToWord'));
      expect(question.toString(), contains('Ape'));
    });
  });

  group('AssociationQuestion.of', () {
    test('senza associazioni non ci sono domande', () {
      expect(AssociationQuestion.of(WordAssociations.empty, _toWord), isEmpty);
      expect(AssociationQuestion.of(WordAssociations.empty, _toPair), isEmpty);
    });

    test("dalla coppia alla parola c'è una domanda per coppia", () {
      final questions = AssociationQuestion.of(_three(), _toWord);

      expect([for (final q in questions) q.pair], [_aa, _ef, _wf]);
      expect([for (final q in questions) q.word], ['Ape', 'Elefante', 'Wi-Fi']);
      expect(questions.every((q) => q.pairs.length == 1), isTrue);
      expect(questions.every((q) => q.direction == _toWord), isTrue);
    });

    test("dalla parola alla coppia c'è una domanda per parola", () {
      final questions = AssociationQuestion.of(_three(), _toPair);

      expect([for (final q in questions) q.word], ['Ape', 'Elefante', 'Wi-Fi']);
      expect([for (final q in questions) q.pair], [_aa, _ef, _wf]);
      expect(questions.every((q) => q.direction == _toPair), isTrue);
    });

    test('una parola data a due coppie è una sola domanda con le due', () {
      final associations = WordAssociations({
        _aa: 'Ape',
        _bb: 'Ape',
        _ef: 'Elefante',
      });

      final questions = AssociationQuestion.of(associations, _toPair);

      expect(questions, hasLength(2));
      expect(questions.first.word, 'Ape');
      expect(questions.first.pairs, [_aa, _bb]);
      expect(questions.last.pairs, [_ef]);
    });

    test('dalla coppia alla parola due coppie con la stessa parola', () {
      final associations = WordAssociations({_aa: 'Ape', _bb: 'Ape'});

      final questions = AssociationQuestion.of(associations, _toWord);

      expect(questions, hasLength(2));
      expect(questions.map((q) => q.word), ['Ape', 'Ape']);
    });

    test('parole che differiscono per le maiuscole sono diverse', () {
      final associations = WordAssociations({_aa: 'Ape', _bb: 'ape'});

      expect(AssociationQuestion.of(associations, _toPair), hasLength(2));
    });

    test('le domande non cambiano le associazioni', () {
      final associations = _three();

      AssociationQuestion.of(associations, _toWord);

      expect(associations, _three());
    });
  });

  group('WordAssociationExercise: avvio', () {
    test('parte con la prima domanda, nascosta, a zero', () {
      final exercise = _exercise(_three(), _toWord);

      expect(exercise.question?.pair, _aa);
      expect(exercise.isRevealed, isFalse);
      expect(exercise.correct, 0);
      expect(exercise.answered, 0);
      expect(exercise.direction, _toWord);
    });

    test('la prima domanda si sceglie con nextInt', () {
      final exercise = _exercise(_three(), _toWord, index: 2);

      expect(exercise.question?.pair, _wf);
    });

    test('nextInt riceve il numero di domande possibili', () {
      final maxima = <int>[];

      WordAssociationExercise(
        _three(),
        direction: _toWord,
        nextInt: (max) {
          maxima.add(max);
          return 0;
        },
      );

      expect(maxima, [3]);
    });

    test('senza nextInt sceglie una delle domande possibili', () {
      final exercise = WordAssociationExercise(_three(), direction: _toPair);

      expect([_aa, _ef, _wf], contains(exercise.question?.pair));
    });

    test("senza associazioni non c'è nessuna domanda", () {
      final exercise = _exercise(WordAssociations.empty, _toWord);

      expect(exercise.question, isNull);
      expect(exercise.isRevealed, isFalse);
    });

    test('dalla parola alla coppia la domanda è la parola', () {
      final exercise = _exercise(_three(), _toPair, index: 1);

      expect(exercise.question?.direction, _toPair);
      expect(exercise.question?.word, 'Elefante');
      expect(exercise.question?.pairs, [_ef]);
    });
  });

  group('WordAssociationExercise: mostrare la risposta', () {
    test('mostra la risposta e lo dice', () {
      final exercise = _exercise(_three(), _toWord);

      final changed = exercise.reveal();

      expect(changed, isTrue);
      expect(exercise.isRevealed, isTrue);
    });

    test('mostrarla di nuovo non cambia niente', () {
      final exercise = _exercise(_three(), _toWord);
      exercise.reveal();

      expect(exercise.reveal(), isFalse);
      expect(exercise.isRevealed, isTrue);
    });

    test('senza domanda non fa niente', () {
      final exercise = _exercise(WordAssociations.empty, _toWord);

      expect(exercise.reveal(), isFalse);
      expect(exercise.isRevealed, isFalse);
    });

    test('mostrare non conta come risposta', () {
      final exercise = _exercise(_three(), _toWord);

      exercise.reveal();

      expect(exercise.answered, 0);
      expect(exercise.correct, 0);
    });
  });

  group('WordAssociationExercise: valutarsi', () {
    test('giusto conta una risposta giusta', () {
      final exercise = _exercise(_three(), _toWord);
      exercise.reveal();

      final counted = exercise.markRight();

      expect(counted, isTrue);
      expect(exercise.correct, 1);
      expect(exercise.answered, 1);
    });

    test('sbagliato conta una risposta e nessuna giusta', () {
      final exercise = _exercise(_three(), _toWord);
      exercise.reveal();

      final counted = exercise.markWrong();

      expect(counted, isTrue);
      expect(exercise.correct, 0);
      expect(exercise.answered, 1);
    });

    test('senza aver mostrato la risposta non ci si può valutare', () {
      final exercise = _exercise(_three(), _toWord);

      expect(exercise.markRight(), isFalse);
      expect(exercise.markWrong(), isFalse);
      expect(exercise.answered, 0);
      expect(exercise.question?.pair, _aa);
    });

    test('senza domanda non ci si può valutare', () {
      final exercise = _exercise(WordAssociations.empty, _toWord);

      expect(exercise.markRight(), isFalse);
      expect(exercise.answered, 0);
    });

    test('dopo la valutazione arriva la domanda seguente, nascosta', () {
      final exercise = _exercise(_three(), _toWord);
      final first = exercise.question;
      exercise.reveal();

      exercise.markRight();

      expect(exercise.question, isNot(first));
      expect(exercise.isRevealed, isFalse);
    });

    test('la stessa valutazione non si conta due volte', () {
      final exercise = _exercise(_three(), _toWord);
      exercise.reveal();
      exercise.markRight();

      expect(exercise.markRight(), isFalse);
      expect(exercise.answered, 1);
    });

    test('il punteggio somma più risposte', () {
      final exercise = _exercise(_three(), _toWord);

      for (final right in [true, false, true, true]) {
        exercise.reveal();
        if (right) {
          exercise.markRight();
        } else {
          exercise.markWrong();
        }
      }

      expect(exercise.correct, 3);
      expect(exercise.answered, 4);
    });
  });

  group('WordAssociationExercise: la domanda seguente', () {
    test("non è mai uguale alla precedente se ce n'è un'altra", () {
      // Scelta sempre la prima tra le possibili: se la precedente non fosse
      // tolta, uscirebbe sempre la stessa.
      final exercise = _exercise(_three(), _toWord);
      final seen = <LetterPair?>[exercise.question?.pair];

      for (var i = 0; i < 6; i++) {
        exercise.reveal();
        exercise.markRight();
        seen.add(exercise.question?.pair);
      }

      for (var i = 1; i < seen.length; i++) {
        expect(seen[i], isNot(seen[i - 1]), reason: 'domanda $i');
      }
    });

    test('con due domande si alternano', () {
      final associations = WordAssociations({_aa: 'Ape', _ef: 'Elefante'});
      final exercise = _exercise(associations, _toWord);

      final seen = <LetterPair?>[exercise.question?.pair];
      for (var i = 0; i < 3; i++) {
        exercise.reveal();
        exercise.markWrong();
        seen.add(exercise.question?.pair);
      }

      expect(seen, [_aa, _ef, _aa, _ef]);
    });

    test('con una sola domanda si ripete', () {
      final exercise = _exercise(WordAssociations({_aa: 'Ape'}), _toWord);
      exercise.reveal();

      exercise.markRight();

      expect(exercise.question?.pair, _aa);
      expect(exercise.isRevealed, isFalse);
    });

    test('nextInt vede una domanda in meno dopo la prima', () {
      final maxima = <int>[];
      final exercise = WordAssociationExercise(
        _three(),
        direction: _toWord,
        nextInt: (max) {
          maxima.add(max);
          return 0;
        },
      );

      exercise.reveal();
      exercise.markRight();

      expect(maxima, [3, 2]);
    });

    test('dalla parola alla coppia non ripete la stessa parola', () {
      final associations = WordAssociations({
        _aa: 'Ape',
        _bb: 'Ape',
        _ef: 'Elefante',
      });
      final exercise = _exercise(associations, _toPair);
      expect(exercise.question?.word, 'Ape');

      exercise.reveal();
      exercise.markRight();

      expect(exercise.question?.word, 'Elefante');
    });

    test('dalla parola alla coppia una parola doppia ha tutte le coppie', () {
      final associations = WordAssociations({_aa: 'Ape', _bb: 'Ape'});
      final exercise = _exercise(associations, _toPair);

      expect(exercise.question?.pairs, [_aa, _bb]);
    });
  });
}
