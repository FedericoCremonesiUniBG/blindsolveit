import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

import '../fixtures/fake_data_file_codec.dart';
import '../fixtures/fake_user_data_repository.dart';
import '../fixtures/review_attempts.dart';
import '../fixtures/setup_moves_data_of.dart';

/// L'istante in cui i test "esportano": 5 gennaio 2026, per avere mese e
/// giorno a una cifra.
final _now = DateTime(2026, 1, 5, 9, 30);

Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

WordAssociations _associations() => WordAssociations({
  LetterPair('W', 'F'): 'Wi-Fi',
  LetterPair('E', 'F'): 'Elefante',
});

UserPreferences _preferences(Orientation orientation) => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation,
);

void main() {
  late FakeUserDataRepository repository;
  late FakeDataFileCodec codec;
  late OrientationPreference orientation;
  late SetupMovesPreference setupMoves;
  late DataTransferService service;

  setUp(() {
    repository = FakeUserDataRepository();
    codec = FakeDataFileCodec();
    orientation = OrientationPreference();
    setupMoves = SetupMovesPreference();
    service = DataTransferService(
      repository,
      codec: codec,
      preferences: UserPreferencesService(
        repository,
        methodConfig: MethodConfigService(),
        orientation: orientation,
        setupMoves: setupMoves,
      ),
      now: () => _now,
    );
  });

  group('ExportedFile e ImportSummary', () {
    test('due file con lo stesso nome e testo sono uguali', () {
      const first = ExportedFile(fileName: 'a.json', content: 'x');
      const second = ExportedFile(fileName: 'a.json', content: 'x');

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('un nome o un testo diverso fa file diversi', () {
      const file = ExportedFile(fileName: 'a.json', content: 'x');

      expect(file, isNot(const ExportedFile(fileName: 'b.json', content: 'x')));
      expect(file, isNot(const ExportedFile(fileName: 'a.json', content: 'y')));
    });

    test('toString dà il nome del file', () {
      const file = ExportedFile(fileName: 'a.json', content: 'x');

      expect(file.toString(), 'ExportedFile(a.json)');
    });

    test('due riepiloghi uguali sono uguali', () {
      const first = ImportSummary(
        category: DataCategory.solves,
        count: 3,
        duplicates: 1,
      );
      const second = ImportSummary(
        category: DataCategory.solves,
        count: 3,
        duplicates: 1,
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('categoria, numero o doppioni diversi fanno riepiloghi diversi', () {
      const summary = ImportSummary(category: DataCategory.solves, count: 3);

      expect(
        summary,
        isNot(
          const ImportSummary(category: DataCategory.preferences, count: 3),
        ),
      );
      expect(
        summary,
        isNot(const ImportSummary(category: DataCategory.solves, count: 4)),
      );
      expect(
        summary,
        isNot(
          const ImportSummary(
            category: DataCategory.solves,
            count: 3,
            duplicates: 1,
          ),
        ),
      );
    });

    test('i doppioni partono da 0', () {
      const summary = ImportSummary(category: DataCategory.solves, count: 3);

      expect(summary.duplicates, 0);
    });

    test('toString dà categoria, numero e doppioni', () {
      const summary = ImportSummary(
        category: DataCategory.setupMoves,
        count: 1,
        duplicates: 2,
      );

      expect(summary.toString(), 'ImportSummary(setup_moves, 1, 2)');
    });
  });

  group('DataTransferService: nome del file', () {
    for (final category in DataCategory.values) {
      test('il file di ${category.key} ha chiave e data', () {
        expect(
          service.fileNameFor(category),
          'blindsolveit_${category.key}_20260105.json',
        );
      });
    }

    test('mese e giorno a due cifre', () {
      final november = DataTransferService(
        repository,
        codec: codec,
        preferences: UserPreferencesService(
          repository,
          methodConfig: MethodConfigService(),
          orientation: orientation,
          setupMoves: setupMoves,
        ),
        now: () => DateTime(2026, 11, 21),
      );

      expect(
        november.fileNameFor(DataCategory.solves),
        'blindsolveit_solves_20261121.json',
      );
    });

    test('senza orologio dato vale la data di oggi', () {
      final real = DataTransferService(
        repository,
        codec: codec,
        preferences: UserPreferencesService(
          repository,
          methodConfig: MethodConfigService(),
          orientation: orientation,
          setupMoves: setupMoves,
        ),
      );

      expect(
        real.fileNameFor(DataCategory.associations),
        matches(RegExp(r'^blindsolveit_associations_\d{8}\.json$')),
      );
    });
  });

  group('DataTransferService: esportazione delle solve', () {
    test('senza solve salvate non dà nessun file', () async {
      final file = await service.export(DataCategory.solves);

      expect(file, isNull);
      expect(repository.loadAllCalls, 1);
      expect(codec.encoded, isEmpty);
    });

    test('con solve salvate dà il file con il testo del formato', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);

      final file = await service.export(DataCategory.solves);

      expect(
        file,
        const ExportedFile(
          fileName: 'blindsolveit_solves_20260105.json',
          content: 'codificato:solves',
        ),
      );
    });

    test('il formato riceve tutte le solve salvate', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await repository.saveAttempt(reviewAttempt(moves: 'R'), Outcome.dnf);

      await service.export(DataCategory.solves);

      final package = codec.encoded.single;
      expect(package, isA<SolvesPackage>());
      expect((package as SolvesPackage).solves, repository.saved);
    });

    test('legge le solve una volta sola', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);

      await service.export(DataCategory.solves);

      expect(repository.loadAllCalls, 1);
    });

    test('se le solve non si leggono lancia lo stesso errore', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      repository.loadFailure = StateError('database chiuso');

      await expectLater(
        service.export(DataCategory.solves),
        throwsA(isA<StateError>()),
      );
      expect(codec.encoded, isEmpty);
    });

    test('se il formato non scrive lancia lo stesso errore', () async {
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      codec.encodeFailure = StateError('formato');

      await expectLater(
        service.export(DataCategory.solves),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('DataTransferService: esportazione delle preferenze', () {
    test('dà le preferenze in memoria, anche se non salvate', () async {
      final file = await service.export(DataCategory.preferences);

      expect(file?.fileName, 'blindsolveit_preferences_20260105.json');
      expect(file?.content, 'codificato:preferences');
      final package = codec.encoded.single as PreferencesPackage;
      expect(package.preferences, _preferences(Orientation.standard));
    });

    test("segue l'orientazione scelta in memoria", () async {
      orientation.choose(_yellowTop());

      await service.export(DataCategory.preferences);

      final package = codec.encoded.single as PreferencesPackage;
      expect(package.preferences, _preferences(_yellowTop()));
    });

    test('non legge né salva niente nel deposito', () async {
      await service.export(DataCategory.preferences);

      expect(repository.preferencesLoadCalls, 0);
      expect(repository.preferencesSaveCalls, 0);
      expect(repository.loadAllCalls, 0);
    });

    test('un errore del deposito non la tocca', () async {
      repository.preferencesFailure = StateError('database chiuso');
      repository.loadFailure = StateError('database chiuso');

      final file = await service.export(DataCategory.preferences);

      expect(file, isNotNull);
    });
  });

  group('DataTransferService: esportazione delle setup moves', () {
    test('dà i dati in uso, di default se non sono cambiati', () async {
      final file = await service.export(DataCategory.setupMoves);

      expect(file?.fileName, 'blindsolveit_setup_moves_20260105.json');
      expect(file?.content, 'codificato:setup_moves');
      final package = codec.encoded.single as SetupMovesPackage;
      expect(package.data, defaultSetupMovesData);
    });

    test('segue i dati messi in uso', () async {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");
      setupMoves.replace(data);

      await service.export(DataCategory.setupMoves);

      final package = codec.encoded.single as SetupMovesPackage;
      expect(package.data, data);
    });

    test('non legge né salva niente nel deposito', () async {
      await service.export(DataCategory.setupMoves);

      expect(repository.setupMovesLoadCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
    });
  });

  group('DataTransferService: esportazione delle associazioni', () {
    test('senza associazioni compilate non dà nessun file', () async {
      final file = await service.export(DataCategory.associations);

      expect(file, isNull);
      expect(repository.wordAssociationsLoadCalls, 1);
      expect(codec.encoded, isEmpty);
    });

    test('con associazioni dà il file con il testo del formato', () async {
      repository.wordAssociations = _associations();

      final file = await service.export(DataCategory.associations);

      expect(
        file,
        const ExportedFile(
          fileName: 'blindsolveit_associations_20260105.json',
          content: 'codificato:associations',
        ),
      );
    });

    test('il formato riceve le associazioni salvate', () async {
      repository.wordAssociations = _associations();

      await service.export(DataCategory.associations);

      final package = codec.encoded.single as AssociationsPackage;
      expect(package.associations, _associations());
    });

    test('se le associazioni non si leggono lancia lo stesso errore', () async {
      repository.wordAssociationsFailure = StateError('database chiuso');

      await expectLater(
        service.export(DataCategory.associations),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('DataTransferService: parse', () {
    test('dà i dati che il formato legge', () {
      final decoded = PreferencesPackage(_preferences(_yellowTop()));
      codec.decoded = decoded;

      final package = service.parse(DataCategory.preferences, 'testo');

      expect(package, same(decoded));
    });

    test('passa al formato la categoria e il testo', () {
      codec.decoded = AssociationsPackage(WordAssociations.empty);

      service.parse(DataCategory.associations, 'il testo del file');

      expect(codec.decodeCalls, [
        (category: DataCategory.associations, text: 'il testo del file'),
      ]);
    });

    test('un file non valido lancia FormatException', () {
      codec.decodeFailure = const FormatException('File rovinato');

      expect(
        () => service.parse(DataCategory.solves, 'testo'),
        throwsFormatException,
      );
    });

    test('non cambia niente: né deposito né memoria', () {
      codec.decoded = PreferencesPackage(_preferences(_yellowTop()));

      service.parse(DataCategory.preferences, 'testo');

      expect(repository.preferencesSaveCalls, 0);
      expect(orientation.current, Orientation.standard);
      expect(repository.addCalls, 0);
    });
  });

  group('DataTransferService: importazione delle solve', () {
    test('aggiunge le solve e dice quante', () async {
      final package = SolvesPackage([
        reviewSaved(savedAt: DateTime.utc(2026, 11, 1)),
        reviewSaved(savedAt: DateTime.utc(2026, 11, 2)),
      ]);

      final summary = await service.apply(package);

      expect(
        summary,
        const ImportSummary(category: DataCategory.solves, count: 2),
      );
      expect(repository.saved, hasLength(2));
      expect(repository.addCalls, 1);
    });

    test('le solve già presenti si contano come doppioni', () async {
      final first = reviewSaved(savedAt: DateTime.utc(2026, 11, 1));
      await repository.addAttempts([first]);

      final summary = await service.apply(
        SolvesPackage([
          first,
          reviewSaved(savedAt: DateTime.utc(2026, 11, 2)),
          reviewSaved(savedAt: DateTime.utc(2026, 11, 3)),
        ]),
      );

      expect(
        summary,
        const ImportSummary(
          category: DataCategory.solves,
          count: 2,
          duplicates: 1,
        ),
      );
      expect(repository.saved, hasLength(3));
    });

    test('un file di sole solve già presenti non aggiunge niente', () async {
      final solve = reviewSaved(savedAt: DateTime.utc(2026, 11, 1));
      await repository.addAttempts([solve]);

      final summary = await service.apply(SolvesPackage([solve]));

      expect(
        summary,
        const ImportSummary(
          category: DataCategory.solves,
          count: 0,
          duplicates: 1,
        ),
      );
      expect(repository.saved, hasLength(1));
    });

    test('un file senza solve non aggiunge niente', () async {
      final summary = await service.apply(SolvesPackage(const []));

      expect(
        summary,
        const ImportSummary(category: DataCategory.solves, count: 0),
      );
    });

    test('se la scrittura fallisce lancia lo stesso errore', () async {
      repository.addFailure = StateError('database chiuso');

      await expectLater(
        service.apply(SolvesPackage([reviewSaved()])),
        throwsA(isA<StateError>()),
      );
      expect(repository.saved, isEmpty);
    });

    test('non tocca preferenze, setup moves e associazioni', () async {
      await service.apply(SolvesPackage([reviewSaved()]));

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
      expect(repository.wordAssociationsSaveCalls, 0);
    });
  });

  group('DataTransferService: importazione delle preferenze', () {
    test("le salva e mette in memoria l'orientazione", () async {
      final preferences = _preferences(_yellowTop());

      final summary = await service.apply(PreferencesPackage(preferences));

      expect(
        summary,
        const ImportSummary(category: DataCategory.preferences, count: 1),
      );
      expect(repository.preferences, preferences);
      expect(orientation.current, _yellowTop());
    });

    test('se il salvataggio fallisce la memoria non cambia', () async {
      repository.preferencesFailure = StateError('database chiuso');

      await expectLater(
        service.apply(PreferencesPackage(_preferences(_yellowTop()))),
        throwsA(isA<StateError>()),
      );

      expect(orientation.current, Orientation.standard);
      expect(repository.preferences, isNull);
    });

    test('non tocca le altre categorie', () async {
      await service.apply(PreferencesPackage(_preferences(_yellowTop())));

      expect(repository.setupMovesSaveCalls, 0);
      expect(repository.addCalls, 0);
      expect(repository.wordAssociationsSaveCalls, 0);
    });
  });

  group('DataTransferService: importazione delle setup moves', () {
    test('le salva e le mette in uso', () async {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");

      final summary = await service.apply(SetupMovesPackage(data));

      expect(
        summary,
        const ImportSummary(category: DataCategory.setupMoves, count: 1),
      );
      expect(repository.setupMoves, data);
      expect(setupMoves.current, data);
    });

    test('se il salvataggio fallisce la memoria non cambia', () async {
      repository.setupMovesFailure = StateError('database chiuso');

      await expectLater(
        service.apply(SetupMovesPackage(setupMovesDataOf())),
        throwsA(isA<StateError>()),
      );

      expect(setupMoves.current, defaultSetupMovesData);
      expect(repository.setupMoves, isNull);
    });

    test('non tocca le altre categorie', () async {
      await service.apply(SetupMovesPackage(setupMovesDataOf()));

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.addCalls, 0);
      expect(repository.wordAssociationsSaveCalls, 0);
    });
  });

  group('DataTransferService: importazione delle associazioni', () {
    test('le salva e conta le coppie compilate', () async {
      final summary = await service.apply(AssociationsPackage(_associations()));

      expect(
        summary,
        const ImportSummary(category: DataCategory.associations, count: 2),
      );
      expect(repository.wordAssociations, _associations());
    });

    test("sostituiscono quelle che c'erano", () async {
      repository.wordAssociations = WordAssociations({
        LetterPair('A', 'B'): 'Albero',
      });

      await service.apply(AssociationsPackage(_associations()));

      expect(repository.wordAssociations, _associations());
      expect(repository.wordAssociations.filledCount, 2);
    });

    test('un file senza coppie cancella le associazioni', () async {
      repository.wordAssociations = _associations();

      final summary = await service.apply(
        AssociationsPackage(WordAssociations.empty),
      );

      expect(
        summary,
        const ImportSummary(category: DataCategory.associations, count: 0),
      );
      expect(repository.wordAssociations, WordAssociations.empty);
    });

    test('se il salvataggio fallisce restano quelle di prima', () async {
      repository.wordAssociations = WordAssociations({
        LetterPair('A', 'B'): 'Albero',
      });
      repository.wordAssociationsFailure = StateError('database chiuso');

      await expectLater(
        service.apply(AssociationsPackage(_associations())),
        throwsA(isA<StateError>()),
      );

      expect(repository.wordAssociations.filledCount, 1);
    });

    test('non tocca le altre categorie', () async {
      await service.apply(AssociationsPackage(_associations()));

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
      expect(repository.addCalls, 0);
    });
  });
}
