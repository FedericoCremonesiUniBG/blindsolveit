import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';

import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// Un contenitore con il deposito finto.
  ProviderContainer newContainer() {
    return ProviderContainer.test(
      overrides: [userDataRepositoryProvider.overrideWith((ref) => repository)],
    );
  }

  group('savedAttemptProvider', () {
    test('dà il tentativo salvato con quell id', () async {
      final saved = reviewSaved(id: 1);
      repository.saved.add(saved);
      final container = newContainer();
      container.listen(savedAttemptProvider(1), (previous, next) {});

      final loaded = await container.read(savedAttemptProvider(1).future);

      expect(loaded, same(saved));
    });

    test("dà null se nessun tentativo ha quell'id", () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      container.listen(savedAttemptProvider(9), (previous, next) {});

      final loaded = await container.read(savedAttemptProvider(9).future);

      expect(loaded, isNull);
    });

    test('ogni id ha il suo tentativo', () async {
      final first = reviewSaved(id: 1);
      final second = reviewSaved(id: 2);
      repository.saved.addAll([first, second]);
      final container = newContainer();
      container.listen(savedAttemptProvider(1), (previous, next) {});
      container.listen(savedAttemptProvider(2), (previous, next) {});

      expect(await container.read(savedAttemptProvider(1).future), first);
      expect(await container.read(savedAttemptProvider(2).future), second);
    });

    test('quando nessuno lo ascolta si scarta e si rilegge', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      final subscription = container.listen(
        savedAttemptProvider(1),
        (previous, next) {},
      );
      await container.read(savedAttemptProvider(1).future);
      final callsBefore = repository.loadCalls;

      subscription.close();
      await Future<void>.delayed(Duration.zero);
      container.listen(savedAttemptProvider(1), (previous, next) {});
      await container.read(savedAttemptProvider(1).future);

      expect(repository.loadCalls, callsBefore + 1);
    });
  });

  group('attemptSummariesProvider', () {
    test('dà i riepiloghi dal più recente al più vecchio', () async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});

      final summaries = await container.read(attemptSummariesProvider.future);

      expect([for (final summary in summaries) summary.id], [2, 1]);
    });

    test('porta la nota e le cause di ogni solve', () async {
      repository.saved.add(
        reviewSaved(
          note: 'Una nota',
          userCauses: {ErrorCause.recall, ErrorCause.memo},
        ),
      );
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});

      final summaries = await container.read(attemptSummariesProvider.future);

      expect(summaries.single.note, 'Una nota');
      expect(summaries.single.userCauses, {ErrorCause.recall, ErrorCause.memo});
    });

    test('senza solve salvate dà un elenco vuoto', () async {
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});

      final summaries = await container.read(attemptSummariesProvider.future);

      expect(summaries, isEmpty);
    });

    test('quando nessuno lo ascolta si scarta e si rilegge', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      final subscription = container.listen(
        attemptSummariesProvider,
        (previous, next) {},
      );
      await container.read(attemptSummariesProvider.future);
      final callsBefore = repository.loadCalls;

      subscription.close();
      await Future<void>.delayed(Duration.zero);
      container.listen(attemptSummariesProvider, (previous, next) {});
      await container.read(attemptSummariesProvider.future);

      expect(repository.loadCalls, callsBefore + 1);
    });
  });

  group('saveNoteProvider', () {
    test('scrive la nota e le cause e dà true', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();

      final written = await container.read(saveNoteProvider)(
        1,
        note: 'Ho sbagliato B',
        causes: {ErrorCause.memo, ErrorCause.wrongSetup},
      );

      expect(written, isTrue);
      expect(repository.saved.single.note, 'Ho sbagliato B');
      expect(repository.saved.single.userCauses, {
        ErrorCause.memo,
        ErrorCause.wrongSetup,
      });
    });

    test('senza cause scrive solo il testo e toglie quelle di prima', () async {
      repository.saved.add(
        reviewSaved(id: 1, userCauses: {ErrorCause.recall, ErrorCause.memo}),
      );
      final container = newContainer();

      await container.read(saveNoteProvider)(
        1,
        note: 'Solo testo',
        causes: const {},
      );

      expect(repository.saved.single.note, 'Solo testo');
      expect(repository.saved.single.userCauses, isEmpty);
    });

    test('dà false se la solve non esiste', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();

      final written = await container.read(saveNoteProvider)(
        9,
        note: 'No',
        causes: const {},
      );

      expect(written, isFalse);
      expect(repository.saved.single.note, isEmpty);
    });

    test("se il deposito dà errore, l'errore arriva a chi chiama", () async {
      repository.saved.add(reviewSaved(id: 1));
      repository.noteFailure = StateError('database non scrivibile');
      final container = newContainer();

      await expectLater(
        container.read(saveNoteProvider)(
          1,
          note: 'Non scritta',
          causes: const {},
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('dopo la scrittura lo storico si rilegge con la nota nuova', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});
      final before = await container.read(attemptSummariesProvider.future);
      expect(before.single.hasNote, isFalse);
      final callsBefore = repository.loadCalls;

      await container.read(saveNoteProvider)(
        1,
        note: 'Nuova',
        causes: const {},
      );
      await Future<void>.delayed(Duration.zero);
      final after = await container.read(attemptSummariesProvider.future);

      expect(repository.loadCalls, callsBefore + 1);
      expect(after.single.note, 'Nuova');
    });

    test('se non scrive nulla lo storico non si rilegge', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});
      await container.read(attemptSummariesProvider.future);
      final callsBefore = repository.loadCalls;

      await container.read(saveNoteProvider)(9, note: 'No', causes: const {});
      await Future<void>.delayed(Duration.zero);

      expect(repository.loadCalls, callsBefore);
    });

    test('non rilegge la solve aperta nella revisione', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      container.listen(savedAttemptProvider(1), (previous, next) {});
      await container.read(savedAttemptProvider(1).future);
      final callsBefore = repository.loadCalls;

      await container.read(saveNoteProvider)(
        1,
        note: 'Scritta',
        causes: const {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(repository.loadCalls, callsBefore);
    });
  });

  group('deleteAttemptProvider', () {
    test('toglie la solve dal deposito e dà true', () async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      final container = newContainer();

      final deleted = await container.read(deleteAttemptProvider)(1);

      expect(deleted, isTrue);
      expect([for (final item in repository.saved) item.id], [2]);
      expect(repository.deleteCalls, 1);
    });

    test('dà false se la solve non esiste e non toglie niente', () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();

      final deleted = await container.read(deleteAttemptProvider)(9);

      expect(deleted, isFalse);
      expect(repository.saved, hasLength(1));
    });

    test("se il deposito dà errore, l'errore arriva a chi chiama", () async {
      repository.saved.add(reviewSaved(id: 1));
      repository.deleteFailure = StateError('database non scrivibile');
      final container = newContainer();

      await expectLater(
        container.read(deleteAttemptProvider)(1),
        throwsA(isA<StateError>()),
      );
      expect(repository.saved, hasLength(1));
    });

    test("dopo l'eliminazione lo storico si rilegge senza la solve", () async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});
      final before = await container.read(attemptSummariesProvider.future);
      expect(before, hasLength(2));
      final callsBefore = repository.loadCalls;

      await container.read(deleteAttemptProvider)(2);
      await Future<void>.delayed(Duration.zero);
      final after = await container.read(attemptSummariesProvider.future);

      expect(repository.loadCalls, callsBefore + 1);
      expect([for (final summary in after) summary.id], [1]);
    });

    test("lo storico si rilegge anche se la solve non c'era più", () async {
      repository.saved.add(reviewSaved(id: 1));
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});
      await container.read(attemptSummariesProvider.future);
      final callsBefore = repository.loadCalls;

      await container.read(deleteAttemptProvider)(9);
      await Future<void>.delayed(Duration.zero);
      await container.read(attemptSummariesProvider.future);

      expect(repository.loadCalls, callsBefore + 1);
    });

    test('se il deposito dà errore lo storico non si rilegge', () async {
      repository.saved.add(reviewSaved(id: 1));
      repository.deleteFailure = StateError('database non scrivibile');
      final container = newContainer();
      container.listen(attemptSummariesProvider, (previous, next) {});
      await container.read(attemptSummariesProvider.future);
      final callsBefore = repository.loadCalls;

      await expectLater(
        container.read(deleteAttemptProvider)(1),
        throwsA(isA<StateError>()),
      );
      await Future<void>.delayed(Duration.zero);

      expect(repository.loadCalls, callsBefore);
    });

    test('non rilegge la solve aperta nella revisione', () async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      final container = newContainer();
      container.listen(savedAttemptProvider(1), (previous, next) {});
      await container.read(savedAttemptProvider(1).future);
      final callsBefore = repository.loadCalls;

      await container.read(deleteAttemptProvider)(2);
      await Future<void>.delayed(Duration.zero);

      expect(repository.loadCalls, callsBefore);
    });

    test('un id tolto non si riassegna a una solve nuova', () async {
      final container = newContainer();
      final first = await repository.saveAttempt(reviewAttempt(), Outcome.dnf);
      await container.read(deleteAttemptProvider)(first);

      final second = await repository.saveAttempt(reviewAttempt(), Outcome.dnf);

      expect(second, isNot(first));
    });
  });

  group('solveReviewPresenterProvider', () {
    test('dà il presenter della revisione', () {
      final container = newContainer();

      final presenter = container.read(solveReviewPresenterProvider);

      expect(presenter, isA<SolveReviewPresenter>());
    });

    test('ogni lettura dà lo stesso presenter', () {
      final container = newContainer();

      final first = container.read(solveReviewPresenterProvider);
      final second = container.read(solveReviewPresenterProvider);

      expect(second, same(first));
    });
  });
}
