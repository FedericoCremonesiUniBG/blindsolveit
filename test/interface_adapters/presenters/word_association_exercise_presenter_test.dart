import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_presenter.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

import '../../fixtures/stream_helpers.dart';

final _aa = LetterPair('A', 'A');
final _ef = LetterPair('E', 'F');

WordAssociationExercisePresenter _presenter(
  WordAssociations associations,
  AssociationDirection direction,
) {
  return WordAssociationExercisePresenter(
    WordAssociationExercise(
      associations,
      direction: direction,
      nextInt: (max) => 0,
    ),
  );
}

void main() {
  late WordAssociationExercisePresenter presenter;

  setUp(() {
    presenter = _presenter(
      WordAssociations({_aa: 'Ape', _ef: 'Elefante'}),
      AssociationDirection.pairToWord,
    );
    addTearDown(presenter.dispose);
  });

  group('WordAssociationExercisePresenter: stato', () {
    test("all'inizio ha la prima domanda, nascosta, a zero", () {
      final state = presenter.state;

      expect(state.direction, AssociationDirection.pairToWord);
      expect(state.question?.pair, _aa);
      expect(state.question?.word, 'Ape');
      expect(state.isRevealed, isFalse);
      expect(state.correct, 0);
      expect(state.answered, 0);
    });

    test('senza associazioni non ha nessuna domanda', () {
      final empty = _presenter(
        WordAssociations.empty,
        AssociationDirection.wordToPair,
      );
      addTearDown(empty.dispose);

      expect(empty.state.question, isNull);
      expect(empty.state.direction, AssociationDirection.wordToPair);
    });

    test('dalla parola alla coppia la domanda è la parola', () {
      final reverse = _presenter(
        WordAssociations({_ef: 'Elefante'}),
        AssociationDirection.wordToPair,
      );
      addTearDown(reverse.dispose);

      expect(reverse.state.question?.word, 'Elefante');
      expect(reverse.state.question?.pairs, [_ef]);
    });
  });

  group('WordAssociationExercisePresenter: comandi', () {
    test('mostrare la risposta cambia lo stato', () {
      presenter.reveal();

      expect(presenter.state.isRevealed, isTrue);
    });

    test('giusto conta e porta alla domanda seguente', () {
      presenter.reveal();

      presenter.markRight();

      final state = presenter.state;
      expect(state.correct, 1);
      expect(state.answered, 1);
      expect(state.question?.pair, _ef);
      expect(state.isRevealed, isFalse);
    });

    test('sbagliato conta una risposta e nessuna giusta', () {
      presenter.reveal();

      presenter.markWrong();

      expect(presenter.state.correct, 0);
      expect(presenter.state.answered, 1);
    });

    test('valutarsi senza aver mostrato la risposta non fa niente', () {
      presenter.markRight();
      presenter.markWrong();

      expect(presenter.state.answered, 0);
      expect(presenter.state.question?.pair, _aa);
    });
  });

  group('WordAssociationExercisePresenter: flusso degli stati', () {
    test('ogni comando che cambia qualcosa manda uno stato', () async {
      final states = collect(presenter.changes);

      presenter.reveal();
      presenter.markRight();
      await settle();

      expect(states, hasLength(2));
      expect(states.first.isRevealed, isTrue);
      expect(states.last.answered, 1);
    });

    test('un comando che non cambia niente non manda niente', () async {
      final states = collect(presenter.changes);

      presenter.markRight();
      presenter.markWrong();
      presenter.reveal();
      presenter.reveal();
      await settle();

      expect(states, hasLength(1));
    });

    test('senza domanda non manda niente', () async {
      final empty = _presenter(
        WordAssociations.empty,
        AssociationDirection.pairToWord,
      );
      addTearDown(empty.dispose);
      final states = collect(empty.changes);

      empty.reveal();
      empty.markRight();
      await settle();

      expect(states, isEmpty);
    });

    test('dopo dispose il flusso è chiuso e i comandi non lanciano', () async {
      final closed = presenter.changes.isEmpty;

      await presenter.dispose();

      expect(await closed, isTrue);
      expect(() => presenter.reveal(), returnsNormally);
      expect(() => presenter.markRight(), returnsNormally);
    });
  });
}
