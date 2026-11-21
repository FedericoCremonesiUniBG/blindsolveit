import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_presenter.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/stream_helpers.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');

void main() {
  late FakeUserDataRepository repository;
  late WordAssociationManager manager;
  late WordAssociationsPresenter presenter;

  setUp(() async {
    repository = FakeUserDataRepository();
    manager = WordAssociationManager(repository);
    presenter = WordAssociationsPresenter(manager);
    addTearDown(presenter.dispose);
  });

  group('WordAssociationsPresenter: stato iniziale', () {
    test('non ha niente di scelto', () {
      final state = presenter.state;

      expect(state.firstFace, isNull);
      expect(state.firstLetter, isNull);
      expect(state.secondFace, isNull);
      expect(state.secondLetter, isNull);
      expect(state.pair, isNull);
      expect(state.word, isEmpty);
    });

    test('conta le coppie compilate', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await manager.load();

      expect(presenter.state.filledCount, 1);
    });

    test('le associazioni sono quelle del manager', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await manager.load();

      expect(presenter.associations, manager.current);
    });
  });

  group('WordAssociationsPresenter: scelta della prima lettera', () {
    test('scegliere la faccia la mette nello stato', () {
      presenter.selectFirstFace(LetterFace.down);

      expect(presenter.state.firstFace, LetterFace.down);
      expect(presenter.state.firstLetter, isNull);
    });

    test('scegliere la lettera la mette nello stato', () {
      presenter.selectFirstFace(LetterFace.down);

      presenter.selectFirstLetter('W');

      expect(presenter.state.firstLetter, 'W');
    });

    test('la lettera si può scegliere solo tra quelle della faccia', () {
      presenter.selectFirstFace(LetterFace.down);

      presenter.selectFirstLetter('A');

      expect(presenter.state.firstLetter, isNull);
    });

    test('senza la faccia la lettera non si sceglie', () {
      presenter.selectFirstLetter('W');

      expect(presenter.state.firstLetter, isNull);
    });

    test('senza la lettera si può cambiare faccia', () {
      presenter.selectFirstFace(LetterFace.down);

      presenter.selectFirstFace(LetterFace.left);

      expect(presenter.state.firstFace, LetterFace.left);
    });

    test('scelta la lettera la faccia non si cambia più', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectFirstFace(LetterFace.left);

      expect(presenter.state.firstFace, LetterFace.down);
      expect(presenter.state.firstLetter, 'W');
    });

    test('scelta la lettera nemmeno la stessa faccia si annulla', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectFirstFace(LetterFace.down);

      expect(presenter.state.firstFace, LetterFace.down);
      expect(presenter.state.firstLetter, 'W');
    });

    test('toccare di nuovo la faccia scelta annulla la scelta', () {
      presenter.selectFirstFace(LetterFace.down);

      presenter.selectFirstFace(LetterFace.down);

      expect(presenter.state.firstFace, isNull);
    });

    test('toccare di nuovo la lettera scelta la annulla', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectFirstLetter('W');

      expect(presenter.state.firstLetter, isNull);
      expect(presenter.state.firstFace, LetterFace.down);
    });

    test('annullata la lettera si può cambiare faccia', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');
      presenter.selectFirstLetter('W');

      presenter.selectFirstFace(LetterFace.left);

      expect(presenter.state.firstFace, LetterFace.left);
    });

    test("un'altra lettera della faccia sostituisce quella scelta", () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectFirstLetter('X');

      expect(presenter.state.firstLetter, 'X');
    });
  });

  group('WordAssociationsPresenter: scelta della seconda lettera', () {
    test('scegliere faccia e lettera le mette nello stato', () {
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');

      expect(presenter.state.secondFace, LetterFace.left);
      expect(presenter.state.secondLetter, 'F');
    });

    test('la lettera si può scegliere solo tra quelle della faccia', () {
      presenter.selectSecondFace(LetterFace.left);

      presenter.selectSecondLetter('A');

      expect(presenter.state.secondLetter, isNull);
    });

    test('senza la faccia la lettera non si sceglie', () {
      presenter.selectSecondLetter('F');

      expect(presenter.state.secondLetter, isNull);
    });

    test('scelta la lettera la faccia non si cambia più', () {
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');

      presenter.selectSecondFace(LetterFace.right);

      expect(presenter.state.secondFace, LetterFace.left);
      expect(presenter.state.secondLetter, 'F');
    });

    test('toccare di nuovo la faccia scelta annulla la scelta', () {
      presenter.selectSecondFace(LetterFace.left);

      presenter.selectSecondFace(LetterFace.left);

      expect(presenter.state.secondFace, isNull);
    });

    test('toccare di nuovo la lettera scelta la annulla', () {
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');

      presenter.selectSecondLetter('F');

      expect(presenter.state.secondLetter, isNull);
      expect(presenter.state.secondFace, LetterFace.left);
    });

    test('annullata la lettera si può cambiare faccia', () {
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');
      presenter.selectSecondLetter('F');

      presenter.selectSecondFace(LetterFace.right);

      expect(presenter.state.secondFace, LetterFace.right);
    });

    test('la prima lettera bloccata non blocca la seconda faccia', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectSecondFace(LetterFace.left);

      expect(presenter.state.secondFace, LetterFace.left);
    });

    test('cambiare la seconda faccia lascia la prima lettera', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      presenter.selectSecondFace(LetterFace.left);

      expect(presenter.state.firstLetter, 'W');
    });

    test('cambiare la prima faccia lascia la seconda lettera', () {
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');

      presenter.selectFirstFace(LetterFace.down);

      expect(presenter.state.secondLetter, 'F');
    });
  });

  group('WordAssociationsPresenter: la coppia', () {
    void pickWf() {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');
    }

    test("c'è quando le due lettere sono scelte", () {
      pickWf();

      expect(presenter.state.pair, _wf);
    });

    test("non c'è con una sola lettera", () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');

      expect(presenter.state.pair, isNull);
    });

    test('la parola è quella salvata per la coppia', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await manager.load();

      pickWf();

      expect(presenter.state.word, 'Wi-Fi');
    });

    test('una coppia senza parola ha la parola vuota', () async {
      repository.wordAssociations = WordAssociations({_ef: 'Elefante'});
      await manager.load();

      pickWf();

      expect(presenter.state.word, isEmpty);
    });

    test('selectPair sceglie facce e lettere in una volta', () {
      presenter.selectPair(_wf);

      final state = presenter.state;
      expect(state.firstFace, LetterFace.down);
      expect(state.firstLetter, 'W');
      expect(state.secondFace, LetterFace.left);
      expect(state.secondLetter, 'F');
      expect(state.pair, _wf);
    });

    test('selectPair sostituisce la scelta di prima', () {
      pickWf();

      presenter.selectPair(_ef);

      expect(presenter.state.pair, _ef);
      expect(presenter.state.firstFace, LetterFace.left);
    });
  });

  group('WordAssociationsPresenter: flusso degli stati', () {
    test('ogni passo che cambia qualcosa manda uno stato', () async {
      final states = collect(presenter.changes);

      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');
      await settle();

      expect(states, hasLength(2));
      expect(states.last.firstLetter, 'W');
    });

    test('un passo che non cambia niente non manda niente', () async {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectFirstLetter('W');
      final states = collect(presenter.changes);

      presenter.selectFirstFace(LetterFace.left);
      presenter.selectFirstLetter('A');
      presenter.selectSecondLetter('F');
      await settle();

      expect(states, isEmpty);
    });

    test('annullare una scelta manda uno stato', () async {
      presenter.selectFirstFace(LetterFace.down);
      final states = collect(presenter.changes);

      presenter.selectFirstFace(LetterFace.down);
      await settle();

      expect(states, hasLength(1));
      expect(states.single.firstFace, isNull);
    });

    test('selectPair manda uno stato solo', () async {
      final states = collect(presenter.changes);

      presenter.selectPair(_wf);
      await settle();

      expect(states, hasLength(1));
      expect(states.single.pair, _wf);
    });

    test('dopo dispose i passi non lanciano e il flusso è chiuso', () async {
      final closed = presenter.changes.isEmpty;

      await presenter.dispose();

      expect(await closed, isTrue);
      expect(() => presenter.selectFirstFace(LetterFace.up), returnsNormally);
    });
  });

  group('WordAssociationsPresenter: annullare tutta la scelta', () {
    test('senza scelta lo stato non ne ha', () {
      expect(presenter.state.hasSelection, isFalse);
    });

    test("con una faccia sola c'è una scelta da annullare", () {
      presenter.selectSecondFace(LetterFace.left);

      expect(presenter.state.hasSelection, isTrue);
    });

    test('toglie facce e lettere di tutte e due le lettere', () {
      presenter.selectPair(_wf);

      presenter.clearSelection();

      final state = presenter.state;
      expect(state.firstFace, isNull);
      expect(state.firstLetter, isNull);
      expect(state.secondFace, isNull);
      expect(state.secondLetter, isNull);
      expect(state.pair, isNull);
      expect(state.hasSelection, isFalse);
    });

    test('toglie anche una scelta a metà', () {
      presenter.selectFirstFace(LetterFace.down);
      presenter.selectSecondFace(LetterFace.left);
      presenter.selectSecondLetter('F');

      presenter.clearSelection();

      expect(presenter.state.hasSelection, isFalse);
      expect(presenter.state.secondLetter, isNull);
    });

    test('la parola della coppia sparisce dallo stato', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await manager.load();
      presenter.selectPair(_wf);

      presenter.clearSelection();

      expect(presenter.state.word, isEmpty);
    });

    test('dopo aver salvato riporta alla scelta vuota', () async {
      presenter.selectPair(_wf);
      await presenter.save('Wi-Fi');

      presenter.clearSelection();

      expect(presenter.state.pair, isNull);
      expect(presenter.state.filledCount, 1);
    });

    test('le facce tornano selezionabili', () {
      presenter.selectPair(_wf);
      presenter.clearSelection();

      presenter.selectFirstFace(LetterFace.left);

      expect(presenter.state.firstFace, LetterFace.left);
    });

    test('manda uno stato per volta e niente senza scelta', () async {
      final states = collect(presenter.changes);
      presenter.clearSelection();
      presenter.selectPair(_wf);

      presenter.clearSelection();
      presenter.clearSelection();
      await settle();

      expect(states, hasLength(2));
      expect(states.last.hasSelection, isFalse);
    });
  });

  group('WordAssociationsPresenter: salvare la parola', () {
    test('senza una coppia scelta non fa niente e dà null', () async {
      final result = await presenter.save('Wi-Fi');

      expect(result, isNull);
      expect(repository.wordAssociationsSaveCalls, 0);
    });

    test('salva la parola della coppia scelta', () async {
      presenter.selectPair(_wf);

      final result = await presenter.save('Wi-Fi');

      expect(result, WordAssociationSaveResult.saved);
      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
    });

    test('lo stato mostra la parola e il nuovo conteggio', () async {
      presenter.selectPair(_wf);

      await presenter.save('Wi-Fi');

      expect(presenter.state.word, 'Wi-Fi');
      expect(presenter.state.filledCount, 1);
    });

    test('una scrittura che cambia le associazioni manda lo stato', () async {
      presenter.selectPair(_wf);
      final states = collect(presenter.changes);

      await presenter.save('Wi-Fi');
      await settle();

      expect(states, hasLength(1));
      expect(states.single.word, 'Wi-Fi');
      expect(states.single.filledCount, 1);
    });

    test('salvare lo stesso testo non manda un altro stato', () async {
      presenter.selectPair(_wf);
      await presenter.save('Wi-Fi');
      final states = collect(presenter.changes);

      final result = await presenter.save('Wi-Fi');
      await settle();

      expect(result, WordAssociationSaveResult.saved);
      expect(states, isEmpty);
    });

    test('un testo vuoto cancella la parola', () async {
      presenter.selectPair(_wf);
      await presenter.save('Wi-Fi');

      final result = await presenter.save('  ');

      expect(result, WordAssociationSaveResult.cleared);
      expect(presenter.state.word, isEmpty);
      expect(presenter.state.filledCount, 0);
    });

    test('una parola troppo lunga non cambia niente', () async {
      presenter.selectPair(_wf);
      final states = collect(presenter.changes);

      final result = await presenter.save('a' * 41);
      await settle();

      expect(result, WordAssociationSaveResult.tooLong);
      expect(states, isEmpty);
      expect(presenter.state.filledCount, 0);
    });

    test('con il salvataggio che fallisce la parola vale lo stesso', () async {
      presenter.selectPair(_wf);
      repository.wordAssociationsFailure = StateError('database chiuso');
      final states = collect(presenter.changes);

      final result = await presenter.save('Wi-Fi');
      await settle();

      expect(result, WordAssociationSaveResult.notPersisted);
      expect(presenter.state.word, 'Wi-Fi');
      expect(states, hasLength(1));
    });

    test('salvare non cambia la scelta della coppia', () async {
      presenter.selectPair(_wf);

      await presenter.save('Wi-Fi');

      expect(presenter.state.pair, _wf);
    });
  });
}
