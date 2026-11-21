import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

import '../fixtures/fake_user_data_repository.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');

void main() {
  late FakeUserDataRepository repository;
  late WordAssociationManager manager;

  setUp(() {
    repository = FakeUserDataRepository();
    manager = WordAssociationManager(repository);
  });

  group('WordAssociationManager: lettura', () {
    test('prima di load le associazioni sono vuote', () {
      expect(manager.current, WordAssociations.empty);
      expect(repository.wordAssociationsLoadCalls, 0);
    });

    test('load mette in uso le associazioni salvate', () async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});

      await manager.load();

      expect(manager.current.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsLoadCalls, 1);
    });

    test('senza associazioni salvate load le lascia vuote', () async {
      await manager.load();

      expect(manager.current, WordAssociations.empty);
    });

    test('un errore di lettura passa a chi chiama e nulla cambia', () async {
      repository.wordAssociationsFailure = const FormatException('rotto');

      await expectLater(manager.load(), throwsFormatException);

      expect(manager.current, WordAssociations.empty);
    });

    test('load sostituisce le associazioni in uso', () async {
      await manager.load();
      await manager.write(_ef, 'Elefante');
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});

      await manager.load();

      expect(manager.current, WordAssociations({_wf: 'Wi-Fi'}));
    });
  });

  group('WordAssociationManager: scrittura', () {
    test('scrive la parola, la mette in uso e la salva', () async {
      final result = await manager.write(_wf, 'Wi-Fi');

      expect(result, WordAssociationSaveResult.saved);
      expect(manager.current.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsSaveCalls, 1);
    });

    test('ogni scrittura salva tutte le associazioni', () async {
      await manager.write(_wf, 'Wi-Fi');

      await manager.write(_ef, 'Elefante');

      expect(repository.wordAssociations, manager.current);
      expect(repository.wordAssociations.filledCount, 2);
    });

    test('la parola si scrive nella forma normale', () async {
      await manager.write(_wf, '  Wi   Fi  ');

      expect(manager.current.wordOf(_wf), 'Wi Fi');
    });

    test("sostituisce la parola che c'era", () async {
      await manager.write(_wf, 'Wi-Fi');

      await manager.write(_wf, 'Wifi');

      expect(manager.current.wordOf(_wf), 'Wifi');
      expect(manager.current.filledCount, 1);
    });

    test('due coppie possono avere la stessa parola', () async {
      await manager.write(_wf, 'Wi-Fi');

      final result = await manager.write(_ef, 'Wi-Fi');

      expect(result, WordAssociationSaveResult.saved);
      expect(manager.current.filledCount, 2);
    });

    test('un testo vuoto toglie la parola e lo dice', () async {
      await manager.write(_wf, 'Wi-Fi');

      final result = await manager.write(_wf, '   ');

      expect(result, WordAssociationSaveResult.cleared);
      expect(manager.current.isFilled(_wf), isFalse);
      expect(repository.wordAssociations.isFilled(_wf), isFalse);
    });

    test('svuotare una coppia non compilata non cambia niente', () async {
      final result = await manager.write(_wf, '');

      expect(result, WordAssociationSaveResult.cleared);
      expect(manager.current, WordAssociations.empty);
    });

    test('una parola di 40 caratteri è ammessa', () async {
      final result = await manager.write(_wf, 'a' * 40);

      expect(result, WordAssociationSaveResult.saved);
    });

    test('una parola di 41 caratteri non cambia niente', () async {
      await manager.write(_wf, 'Wi-Fi');
      final calls = repository.wordAssociationsSaveCalls;

      final result = await manager.write(_wf, 'a' * 41);

      expect(result, WordAssociationSaveResult.tooLong);
      expect(manager.current.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsSaveCalls, calls);
    });

    test('il limite si conta dopo la normalizzazione', () async {
      final result = await manager.write(_wf, '  ${'a' * 40}  ');

      expect(result, WordAssociationSaveResult.saved);
    });
  });

  group('WordAssociationManager: salvataggio che fallisce', () {
    test("la parola resta in uso e l'esito lo dice", () async {
      repository.wordAssociationsFailure = StateError('database chiuso');

      final result = await manager.write(_wf, 'Wi-Fi');

      expect(result, WordAssociationSaveResult.notPersisted);
      expect(manager.current.wordOf(_wf), 'Wi-Fi');
    });

    test('non lancia mai', () async {
      repository.wordAssociationsFailure = Exception('qualunque errore');

      await expectLater(manager.write(_wf, 'Wi-Fi'), completes);
    });

    test('una scrittura seguente salva anche quella non salvata', () async {
      repository.wordAssociationsFailure = StateError('database chiuso');
      await manager.write(_wf, 'Wi-Fi');
      repository.wordAssociationsFailure = null;

      final result = await manager.write(_ef, 'Elefante');

      expect(result, WordAssociationSaveResult.saved);
      expect(repository.wordAssociations.filledCount, 2);
    });

    test('togliere una parola senza poterla salvare lo dice', () async {
      await manager.write(_wf, 'Wi-Fi');
      repository.wordAssociationsFailure = StateError('database chiuso');

      final result = await manager.write(_wf, '');

      expect(result, WordAssociationSaveResult.notPersisted);
      expect(manager.current.isFilled(_wf), isFalse);
    });
  });
}
