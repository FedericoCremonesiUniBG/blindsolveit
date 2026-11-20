import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';

import '../../fixtures/fake_user_data_repository.dart';

const _entry = SetupMovesEntry.edgeSetup('L');

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// Un contenitore con il deposito finto, con l'editor e il presenter tenuti
  /// in vita come fa la sezione aperta.
  ProviderContainer newContainer() {
    final container = ProviderContainer.test(
      overrides: [userDataRepositoryProvider.overrideWith((ref) => repository)],
    );
    container.listen(setupMovesEditorProvider, (previous, next) {});
    container.listen(setupMovesPresenterProvider, (previous, next) {});
    return container;
  }

  group('setupMovesEditorProvider', () {
    test('parte dalle mosse in uso, quelle di default', () {
      final container = newContainer();

      final editor = container.read(setupMovesEditorProvider);

      expect(editor.data, defaultSetupMovesData);
      expect(editor.data, container.read(setupMovesPreferenceProvider).current);
    });

    test('una scrittura salva le mosse sul deposito', () async {
      final container = newContainer();
      final editor = container.read(setupMovesEditorProvider);

      final result = await editor.write(_entry, 'R U');

      expect(result, SetupMovesSaveResult.saved);
      expect(repository.setupMovesSaveCalls, 1);
      expect(repository.setupMoves!.algorithmOf(_entry).toString(), 'R U');
    });

    test('una scrittura mette le mosse in uso per i tentativi', () async {
      final container = newContainer();
      final editor = container.read(setupMovesEditorProvider);

      await editor.write(_entry, 'R U');

      final inUse = container.read(setupMovesPreferenceProvider).current;
      expect(inUse.algorithmOf(_entry).toString(), 'R U');
    });

    test('non salva le preferenze', () async {
      final container = newContainer();
      final editor = container.read(setupMovesEditorProvider);

      await editor.write(_entry, 'R U');

      expect(repository.preferencesSaveCalls, 0);
    });

    test('se il deposito fallisce le mosse restano in uso', () async {
      repository.setupMovesFailure = StateError('scrittura fallita');
      final container = newContainer();
      final editor = container.read(setupMovesEditorProvider);

      final result = await editor.write(_entry, 'R U');

      expect(result, SetupMovesSaveResult.notPersisted);
      expect(editor.data.algorithmOf(_entry).toString(), 'R U');
    });
  });

  group('setupMovesPresenterProvider', () {
    test('lo stato segue le mosse in uso', () async {
      final container = newContainer();
      final presenter = container.read(setupMovesPresenterProvider);

      await presenter.save(_entry, 'R U');

      expect(presenter.notationOf(_entry), 'R U');
      expect(repository.setupMoves!.algorithmOf(_entry).toString(), 'R U');
    });

    test('è lo stesso presenter a ogni lettura', () {
      final container = newContainer();

      final first = container.read(setupMovesPresenterProvider);
      final second = container.read(setupMovesPresenterProvider);

      expect(second, same(first));
    });
  });
}
