import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

import '../../fixtures/fake_data_file_codec.dart';
import '../../fixtures/fake_file_transfer.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';
import '../../fixtures/setup_moves_data_of.dart';
import '../../fixtures/stream_helpers.dart';

final _now = DateTime(2026, 11, 21, 9);

WordAssociations _associations() =>
    WordAssociations({LetterPair('W', 'F'): 'Wi-Fi'});

UserPreferences _preferences() => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

void main() {
  late FakeUserDataRepository repository;
  late FakeDataFileCodec codec;
  late FakeFileTransfer files;
  late DataTransferPresenter presenter;

  setUp(() {
    repository = FakeUserDataRepository();
    codec = FakeDataFileCodec();
    files = FakeFileTransfer();
    presenter = DataTransferPresenter(
      DataTransferService(
        repository,
        codec: codec,
        preferences: UserPreferencesService(
          repository,
          methodConfig: MethodConfigService(),
          orientation: OrientationPreference(),
          setupMoves: SetupMovesPreference(),
        ),
        now: () => _now,
      ),
      files,
    );
    addTearDown(presenter.dispose);
  });

  /// Una conferma che risponde [answer] e ricorda cosa le è stato chiesto.
  ({Future<bool> Function(DataPackage) confirm, List<DataPackage> asked})
  confirmWith(bool answer) {
    final asked = <DataPackage>[];
    return (
      confirm: (package) async {
        asked.add(package);
        return answer;
      },
      asked: asked,
    );
  }

  group('DataTransferPresenter: stato iniziale', () {
    test('non è occupato e non ha esito', () {
      expect(presenter.state, const DataTransferViewState());
    });
  });

  group('DataTransferPresenter: esportazione', () {
    test("fa salvare il file all'utente e dice che è salvato", () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);

      await presenter.export(DataCategory.solves);

      expect(files.savedFiles, [
        (
          fileName: 'blindsolveit_solves_20261121.json',
          content: 'codificato:solves',
        ),
      ]);
      expect(
        presenter.state,
        const DataTransferViewState(
          notice: DataTransferNotice(
            DataTransferNoticeKind.exported,
            DataCategory.solves,
          ),
        ),
      );
    });

    test("emette prima lo stato occupato, poi l'esito", () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      final states = collect(presenter.changes);

      await presenter.export(DataCategory.solves);
      await settle();

      expect(states, hasLength(2));
      expect(states[0], const DataTransferViewState(busy: true));
      expect(states[1].busy, isFalse);
      expect(states[1].notice?.kind, DataTransferNoticeKind.exported);
    });

    test('mentre aspetta lo stato è occupato', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      files.saveGate = Completer<void>();

      final running = presenter.export(DataCategory.solves);
      await settle();

      expect(presenter.state.busy, isTrue);
      files.saveGate!.complete();
      await running;
      expect(presenter.state.busy, isFalse);
    });

    test("senza solve dice che non c'è niente da esportare", () async {
      await presenter.export(DataCategory.solves);

      expect(files.saveCalls, 0);
      expect(
        presenter.state.notice,
        const DataTransferNotice(
          DataTransferNoticeKind.nothingToExport,
          DataCategory.solves,
        ),
      );
    });

    test("senza associazioni dice che non c'è niente da esportare", () async {
      await presenter.export(DataCategory.associations);

      expect(files.saveCalls, 0);
      expect(
        presenter.state.notice?.kind,
        DataTransferNoticeKind.nothingToExport,
      );
    });

    test('le preferenze si esportano sempre', () async {
      await presenter.export(DataCategory.preferences);

      expect(files.savedFiles.single.fileName, endsWith('.json'));
      expect(files.savedFiles.single.content, 'codificato:preferences');
      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exported);
    });

    test('le setup moves si esportano sempre', () async {
      await presenter.export(DataCategory.setupMoves);

      expect(files.savedFiles.single.content, 'codificato:setup_moves');
      expect(presenter.state.notice?.category, DataCategory.setupMoves);
    });

    test('le associazioni compilate si esportano', () async {
      repository.wordAssociations = _associations();

      await presenter.export(DataCategory.associations);

      expect(files.savedFiles.single.content, 'codificato:associations');
      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exported);
    });

    test("se le solve non si leggono l'esito è un errore", () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      repository.loadFailure = StateError('database chiuso');

      await presenter.export(DataCategory.solves);

      expect(files.saveCalls, 0);
      expect(
        presenter.state,
        const DataTransferViewState(
          notice: DataTransferNotice(
            DataTransferNoticeKind.exportFailed,
            DataCategory.solves,
          ),
        ),
      );
    });

    test("se il formato non scrive l'esito è un errore", () async {
      codec.encodeFailure = StateError('formato');

      await presenter.export(DataCategory.preferences);

      expect(files.saveCalls, 0);
      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exportFailed);
    });

    test("se il salvataggio fallisce l'esito è un errore", () async {
      files.saveFailure = StateError('nessuna app');

      await presenter.export(DataCategory.preferences);

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exportFailed);
      expect(presenter.state.busy, isFalse);
    });

    test("se l'utente annulla il salvataggio non c'è nessun esito", () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      files.userCancelsSave = true;

      await presenter.export(DataCategory.solves);

      expect(files.saveCalls, 1);
      expect(files.savedFiles, isEmpty);
      expect(presenter.state, const DataTransferViewState());
    });

    test("l'annullamento toglie l'esito di prima", () async {
      await presenter.export(DataCategory.solves);
      expect(presenter.state.notice, isNotNull);
      files.userCancelsSave = true;

      await presenter.export(DataCategory.preferences);

      expect(presenter.state, const DataTransferViewState());
    });

    test("dopo l'annullamento si può esportare di nuovo", () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      files.userCancelsSave = true;
      await presenter.export(DataCategory.solves);
      files.userCancelsSave = false;

      await presenter.export(DataCategory.solves);

      expect(files.savedFiles, hasLength(1));
      expect(presenter.state.notice?.kind, DataTransferNoticeKind.exported);
    });

    test("un'esportazione nuova cancella l'esito di prima", () async {
      await presenter.export(DataCategory.solves);
      final states = collect(presenter.changes);

      await presenter.export(DataCategory.preferences);
      await settle();

      expect(states.first, const DataTransferViewState(busy: true));
      expect(states.first.notice, isNull);
    });
  });

  group('DataTransferPresenter: importazione delle solve', () {
    test('aggiunge le solve senza chiedere conferma', () async {
      files.pickResult = 'testo';
      codec.decoded = SolvesPackage([reviewSaved()]);
      final confirm = confirmWith(true);

      await presenter.import(DataCategory.solves, confirm: confirm.confirm);

      expect(confirm.asked, isEmpty);
      expect(repository.saved, hasLength(1));
      expect(
        presenter.state.notice,
        const DataTransferNotice(
          DataTransferNoticeKind.imported,
          DataCategory.solves,
          summary: ImportSummary(category: DataCategory.solves, count: 1),
        ),
      );
    });

    test("dice quante solve c'erano già", () async {
      final solve = reviewSaved();
      await repository.addAttempts([solve]);
      files.pickResult = 'testo';
      codec.decoded = SolvesPackage([solve]);

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(
        presenter.state.notice?.summary,
        const ImportSummary(
          category: DataCategory.solves,
          count: 0,
          duplicates: 1,
        ),
      );
    });

    test("se la scrittura fallisce l'esito è un errore", () async {
      files.pickResult = 'testo';
      codec.decoded = SolvesPackage([reviewSaved()]);
      repository.addFailure = StateError('database chiuso');

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.importFailed);
      expect(repository.saved, isEmpty);
    });
  });

  group('DataTransferPresenter: importazione con sostituzione', () {
    final decodedFor = <DataCategory, DataPackage>{
      DataCategory.preferences: PreferencesPackage(_preferences()),
      DataCategory.setupMoves: SetupMovesPackage(setupMovesDataOf()),
      DataCategory.associations: AssociationsPackage(_associations()),
    };

    for (final MapEntry(key: category, value: package) in decodedFor.entries) {
      test('${category.key}: chiede la conferma con i dati letti', () async {
        files.pickResult = 'testo';
        codec.decoded = package;
        final confirm = confirmWith(true);

        await presenter.import(category, confirm: confirm.confirm);

        expect(confirm.asked, hasLength(1));
        expect(confirm.asked.single, same(package));
      });

      test('${category.key}: confermata, importa', () async {
        files.pickResult = 'testo';
        codec.decoded = package;

        await presenter.import(category, confirm: confirmWith(true).confirm);

        expect(presenter.state.notice?.kind, DataTransferNoticeKind.imported);
        expect(presenter.state.notice?.category, category);
      });

      test('${category.key}: non confermata, non cambia niente', () async {
        files.pickResult = 'testo';
        codec.decoded = package;

        await presenter.import(category, confirm: confirmWith(false).confirm);

        expect(presenter.state, const DataTransferViewState());
        expect(repository.preferencesSaveCalls, 0);
        expect(repository.setupMovesSaveCalls, 0);
        expect(repository.wordAssociationsSaveCalls, 0);
      });
    }

    test('le associazioni importate si salvano', () async {
      files.pickResult = 'testo';
      codec.decoded = AssociationsPackage(_associations());

      await presenter.import(
        DataCategory.associations,
        confirm: confirmWith(true).confirm,
      );

      expect(repository.wordAssociations, _associations());
      expect(presenter.state.notice?.summary?.count, 1);
    });

    test("se la scrittura fallisce l'esito è un errore", () async {
      files.pickResult = 'testo';
      codec.decoded = AssociationsPackage(_associations());
      repository.wordAssociationsFailure = StateError('database chiuso');

      await presenter.import(
        DataCategory.associations,
        confirm: confirmWith(true).confirm,
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.importFailed);
      expect(repository.wordAssociations, WordAssociations.empty);
    });

    test("se la conferma fallisce l'esito è un errore", () async {
      files.pickResult = 'testo';
      codec.decoded = AssociationsPackage(_associations());

      await presenter.import(
        DataCategory.associations,
        confirm: (_) async => throw StateError('finestra chiusa'),
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.importFailed);
      expect(presenter.state.busy, isFalse);
      expect(repository.wordAssociationsSaveCalls, 0);
    });
  });

  group('DataTransferPresenter: file scelto', () {
    test("se l'utente annulla la scelta non c'è nessun esito", () async {
      files.pickResult = null;
      final confirm = confirmWith(true);

      await presenter.import(
        DataCategory.preferences,
        confirm: confirm.confirm,
      );

      expect(presenter.state, const DataTransferViewState());
      expect(codec.decodeCalls, isEmpty);
      expect(confirm.asked, isEmpty);
    });

    test('il testo scelto va al formato con la categoria', () async {
      files.pickResult = 'il contenuto';
      codec.decoded = SolvesPackage(const []);

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(codec.decodeCalls, [
        (category: DataCategory.solves, text: 'il contenuto'),
      ]);
    });

    test('un file non valido dà un esito con il motivo', () async {
      files.pickResult = 'testo';
      codec.decodeFailure = const FormatException('Versione non supportata');
      final confirm = confirmWith(true);

      await presenter.import(
        DataCategory.preferences,
        confirm: confirm.confirm,
      );

      expect(
        presenter.state.notice,
        const DataTransferNotice(
          DataTransferNoticeKind.invalidFile,
          DataCategory.preferences,
          detail: 'Versione non supportata',
        ),
      );
      expect(confirm.asked, isEmpty);
      expect(repository.preferencesSaveCalls, 0);
    });

    test('un file che non è testo dà un esito di file non valido', () async {
      files.pickFailure = const FormatException('Il file non è un testo');

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(presenter.state.notice?.kind, DataTransferNoticeKind.invalidFile);
      expect(presenter.state.notice?.detail, 'Il file non è un testo');
    });

    test('un file che non si apre dà un esito di file non leggibile', () async {
      files.pickFailure = StateError('permesso negato');

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(
        presenter.state.notice,
        const DataTransferNotice(
          DataTransferNoticeKind.unreadableFile,
          DataCategory.solves,
        ),
      );
    });

    test('dopo un errore lo stato non è più occupato', () async {
      files.pickFailure = StateError('permesso negato');

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );

      expect(presenter.state.busy, isFalse);
    });

    test("emette prima lo stato occupato, poi l'esito", () async {
      files.pickResult = 'testo';
      codec.decoded = SolvesPackage([reviewSaved()]);
      final states = collect(presenter.changes);

      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );
      await settle();

      expect(states, hasLength(2));
      expect(states[0].busy, isTrue);
      expect(states[1].notice?.kind, DataTransferNoticeKind.imported);
    });

    test("mentre l'utente sceglie il file lo stato è occupato", () async {
      files.pickGate = Completer<void>();

      final running = presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );
      await settle();

      expect(presenter.state.busy, isTrue);
      files.pickGate!.complete();
      await running;
      expect(presenter.state.busy, isFalse);
    });
  });

  group('DataTransferPresenter: una operazione alla volta', () {
    test("un'esportazione in corso ignora un'altra esportazione", () async {
      files.saveGate = Completer<void>();

      final first = presenter.export(DataCategory.preferences);
      await settle();
      await presenter.export(DataCategory.setupMoves);
      files.saveGate!.complete();
      await first;

      expect(files.saveCalls, 1);
      expect(files.savedFiles.single.content, 'codificato:preferences');
    });

    test("un'esportazione in corso ignora un'importazione", () async {
      files.saveGate = Completer<void>();

      final first = presenter.export(DataCategory.preferences);
      await settle();
      await presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );
      files.saveGate!.complete();
      await first;

      expect(files.pickCalls, 0);
    });

    test("un'importazione in corso ignora un'esportazione", () async {
      files.pickGate = Completer<void>();

      final first = presenter.import(
        DataCategory.solves,
        confirm: confirmWith(true).confirm,
      );
      await settle();
      await presenter.export(DataCategory.preferences);
      files.pickGate!.complete();
      await first;

      expect(files.saveCalls, 0);
    });

    test("finita un'operazione se ne può fare un'altra", () async {
      await presenter.export(DataCategory.preferences);
      await presenter.export(DataCategory.setupMoves);

      expect(files.saveCalls, 2);
    });
  });

  group('DataTransferPresenter: dispose', () {
    test('chiude il flusso degli stati', () async {
      var done = false;
      presenter.changes.listen((_) {}, onDone: () => done = true);

      await presenter.dispose();
      await settle();

      expect(done, isTrue);
    });

    test("un'operazione che finisce dopo dispose non lancia", () async {
      files.saveGate = Completer<void>();

      final running = presenter.export(DataCategory.preferences);
      await settle();
      await presenter.dispose();
      files.saveGate!.complete();

      await expectLater(running, completes);
    });
  });
}
