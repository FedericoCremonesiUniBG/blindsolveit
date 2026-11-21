import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/word_association_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_presenter.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

import '../../fixtures/fake_user_data_repository.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// Un contenitore con il deposito finto, con il manager e il presenter tenuti
  /// in vita come fa la sezione aperta. Un provider che fallisce non si
  /// riprova da solo: la prova guarda lo stato di errore, senza timer in
  /// attesa.
  ProviderContainer newContainer() {
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [userDataRepositoryProvider.overrideWith((ref) => repository)],
    );
    container.listen(wordAssociationManagerProvider, (previous, next) {});
    container.listen(wordAssociationsPresenterProvider, (previous, next) {});
    return container;
  }

  /// Il presenter dell'esercizio nel [direction] del [container], quando ha
  /// finito di leggere; il provider resta in vita finché il contenitore.
  Future<WordAssociationExercisePresenter> exerciseOf(
    ProviderContainer container,
    AssociationDirection direction,
  ) {
    final provider = wordAssociationExercisePresenterProvider(direction);
    container.listen(provider, (previous, next) {});
    return container.read(provider.future);
  }

  /// Il manager del [container], quando ha finito di leggere.
  Future<WordAssociationManager> managerOf(ProviderContainer container) =>
      container.read(wordAssociationManagerProvider.future);

  /// Il presenter del [container], quando ha finito di leggere.
  Future<WordAssociationsPresenter> presenterOf(ProviderContainer container) =>
      container.read(wordAssociationsPresenterProvider.future);

  group('wordAssociationManagerProvider', () {
    test('è in caricamento finché le associazioni non sono lette', () async {
      final container = newContainer();

      expect(container.read(wordAssociationManagerProvider).isLoading, isTrue);

      await managerOf(container);

      expect(container.read(wordAssociationManagerProvider).hasValue, isTrue);
    });

    test('parte dalle associazioni salvate', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final container = newContainer();

      final manager = await managerOf(container);

      expect(manager.current.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsLoadCalls, 1);
    });

    test('senza associazioni salvate parte vuoto', () async {
      final container = newContainer();

      final manager = await managerOf(container);

      expect(manager.current, WordAssociations.empty);
    });

    test('una scrittura salva sul deposito', () async {
      final container = newContainer();
      final manager = await managerOf(container);

      final result = await manager.write(_wf, 'Wi-Fi');

      expect(result, WordAssociationSaveResult.saved);
      expect(repository.wordAssociationsSaveCalls, 1);
      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
    });

    test('è lo stesso manager a ogni lettura', () async {
      final container = newContainer();

      final first = await managerOf(container);
      final second = await managerOf(container);

      expect(second, same(first));
    });

    test('ogni apertura rilegge le associazioni dal deposito', () async {
      final first = newContainer();
      final firstManager = await managerOf(first);
      await firstManager.write(_wf, 'Wi-Fi');

      final second = newContainer();
      final secondManager = await managerOf(second);

      expect(secondManager.current.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsLoadCalls, 2);
    });

    test('se la lettura fallisce lo stato è di errore', () async {
      repository.wordAssociationsFailure = const FormatException('rotto');
      final container = newContainer();

      await expectLater(managerOf(container), throwsFormatException);

      expect(container.read(wordAssociationManagerProvider).hasError, isTrue);
    });

    test('invalidare il provider rilegge, per riprovare', () async {
      repository.wordAssociationsFailure = const FormatException('rotto');
      final container = newContainer();
      await expectLater(managerOf(container), throwsFormatException);
      repository.wordAssociationsFailure = null;
      repository.wordAssociations = WordAssociations({_ef: 'Elefante'});

      container.invalidate(wordAssociationManagerProvider);
      final manager = await managerOf(container);

      expect(manager.current.wordOf(_ef), 'Elefante');
    });
  });

  group('wordAssociationsPresenterProvider', () {
    test('dà un presenter sopra lo stesso manager', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final container = newContainer();

      final presenter = await presenterOf(container);
      final manager = await managerOf(container);

      expect(presenter.associations, same(manager.current));
      expect(presenter.state.filledCount, 1);
    });

    test('è lo stesso presenter a ogni lettura', () async {
      final container = newContainer();

      final first = await presenterOf(container);
      final second = await presenterOf(container);

      expect(second, same(first));
    });

    test('salvare dal presenter scrive sul deposito', () async {
      final container = newContainer();
      final presenter = await presenterOf(container);
      presenter.selectPair(_wf);

      await presenter.save('Wi-Fi');

      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
    });

    test('il presenter chiude il flusso con il contenitore', () async {
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
      );
      container.listen(wordAssociationsPresenterProvider, (previous, next) {});
      final presenter = await presenterOf(container);
      final closed = presenter.changes.isEmpty;

      container.dispose();

      expect(await closed, isTrue);
    });
  });

  group('wordAssociationExercisePresenterProvider', () {
    test('è in caricamento finché le associazioni non sono lette', () async {
      final container = newContainer();
      final provider = wordAssociationExercisePresenterProvider(
        AssociationDirection.pairToWord,
      );
      container.listen(provider, (previous, next) {});

      expect(container.read(provider).isLoading, isTrue);

      await container.read(provider.future);

      expect(container.read(provider).hasValue, isTrue);
    });

    test('parte dalle associazioni salvate, nel verso chiesto', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final container = newContainer();

      final presenter = await exerciseOf(
        container,
        AssociationDirection.wordToPair,
      );

      expect(presenter.state.direction, AssociationDirection.wordToPair);
      expect(presenter.state.question?.word, 'Wi-Fi');
      expect(presenter.state.question?.pairs, [_wf]);
    });

    test('senza associazioni non ha nessuna domanda', () async {
      final container = newContainer();

      final presenter = await exerciseOf(
        container,
        AssociationDirection.pairToWord,
      );

      expect(presenter.state.question, isNull);
    });

    test('i due versi sono due presenter diversi', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final container = newContainer();

      final toWord = await exerciseOf(
        container,
        AssociationDirection.pairToWord,
      );
      final toPair = await exerciseOf(
        container,
        AssociationDirection.wordToPair,
      );

      expect(toWord, isNot(same(toPair)));
      expect(toWord.state.direction, AssociationDirection.pairToWord);
      expect(toPair.state.direction, AssociationDirection.wordToPair);
    });

    test('è lo stesso presenter a ogni lettura', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final container = newContainer();

      final first = await exerciseOf(
        container,
        AssociationDirection.pairToWord,
      );
      final second = await exerciseOf(
        container,
        AssociationDirection.pairToWord,
      );

      expect(second, same(first));
    });

    test('ogni apertura riparte da zero', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      final first = newContainer();
      final firstPresenter = await exerciseOf(
        first,
        AssociationDirection.pairToWord,
      );
      firstPresenter.reveal();
      firstPresenter.markRight();

      final second = newContainer();
      final secondPresenter = await exerciseOf(
        second,
        AssociationDirection.pairToWord,
      );

      expect(firstPresenter.state.answered, 1);
      expect(secondPresenter.state.answered, 0);
    });

    test('usa anche le associazioni appena scritte', () async {
      final container = newContainer();
      final manager = await managerOf(container);
      await manager.write(_ef, 'Elefante');

      final presenter = await exerciseOf(
        container,
        AssociationDirection.pairToWord,
      );

      expect(presenter.state.question?.pair, _ef);
    });

    test('se la lettura fallisce è di errore e si può riprovare', () async {
      repository.wordAssociationsFailure = const FormatException('rotto');
      final container = newContainer();
      final provider = wordAssociationExercisePresenterProvider(
        AssociationDirection.pairToWord,
      );
      container.listen(provider, (previous, next) {});
      await expectLater(container.read(provider.future), throwsFormatException);
      expect(container.read(provider).hasError, isTrue);
      repository.wordAssociationsFailure = null;
      repository.wordAssociations = WordAssociations({_ef: 'Elefante'});

      container.invalidate(wordAssociationManagerProvider);
      final presenter = await container.read(provider.future);

      expect(presenter.state.question?.pair, _ef);
    });

    test('il presenter chiude il flusso con il contenitore', () async {
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
      );
      final provider = wordAssociationExercisePresenterProvider(
        AssociationDirection.pairToWord,
      );
      container.listen(provider, (previous, next) {});
      final presenter = await container.read(provider.future);
      final closed = presenter.changes.isEmpty;

      container.dispose();

      expect(await closed, isTrue);
    });
  });
}
