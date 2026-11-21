import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

import '../fixtures/fake_user_data_repository.dart';
import '../fixtures/setup_moves_data_of.dart';

Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

UserPreferences _preferences(Orientation orientation) => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation,
);

void main() {
  late FakeUserDataRepository repository;
  late OrientationPreference orientation;
  late SetupMovesPreference setupMoves;
  late UserPreferencesService service;

  setUp(() {
    repository = FakeUserDataRepository();
    orientation = OrientationPreference();
    setupMoves = SetupMovesPreference();
    service = UserPreferencesService(
      repository,
      methodConfig: MethodConfigService(),
      orientation: orientation,
      setupMoves: setupMoves,
    );
  });

  group('UserPreferencesService: valori in uso', () {
    test('currentPreferences dà metodo, schema e orientazione in uso', () {
      expect(service.currentPreferences, _preferences(Orientation.standard));
    });

    test("currentPreferences segue l'orientazione scelta", () {
      orientation.choose(_yellowTop());

      expect(service.currentPreferences, _preferences(_yellowTop()));
    });

    test("currentSetupMoves dà i dati in uso, di default all'inizio", () {
      expect(service.currentSetupMoves, defaultSetupMovesData);
    });

    test('currentSetupMoves segue i dati messi in uso', () {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");
      setupMoves.replace(data);

      expect(service.currentSetupMoves, data);
    });

    test('savePreferences salva i valori di currentPreferences', () async {
      orientation.choose(_yellowTop());

      await service.savePreferences();

      expect(repository.preferences, service.currentPreferences);
    });

    test('saveSetupMoves salva i valori di currentSetupMoves', () async {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");
      setupMoves.replace(data);

      await service.saveSetupMoves();

      expect(repository.setupMoves, data);
    });
  });

  group('UserPreferencesService: applyPreferences', () {
    test("salva le preferenze e mette in memoria l'orientazione", () async {
      await service.applyPreferences(_preferences(_yellowTop()));

      expect(repository.preferences, _preferences(_yellowTop()));
      expect(orientation.current, _yellowTop());
    });

    test('salva una volta sola', () async {
      await service.applyPreferences(_preferences(_yellowTop()));

      expect(repository.preferencesSaveCalls, 1);
    });

    test("se il salvataggio fallisce lancia l'errore", () async {
      repository.preferencesFailure = StateError('database chiuso');

      await expectLater(
        service.applyPreferences(_preferences(_yellowTop())),
        throwsA(isA<StateError>()),
      );

      expect(orientation.current, Orientation.standard);
    });

    test('non tocca le setup moves', () async {
      await service.applyPreferences(_preferences(_yellowTop()));

      expect(setupMoves.current, defaultSetupMovesData);
      expect(repository.setupMovesSaveCalls, 0);
    });
  });

  group('UserPreferencesService: applySetupMoves', () {
    test('salva i dati e li mette in uso', () async {
      final data = setupMovesDataOf(edgeAlgorithm: "R U R' U'");

      await service.applySetupMoves(data);

      expect(repository.setupMoves, data);
      expect(setupMoves.current, data);
    });

    test('salva una volta sola', () async {
      await service.applySetupMoves(setupMovesDataOf());

      expect(repository.setupMovesSaveCalls, 1);
    });

    test("se il salvataggio fallisce lancia l'errore", () async {
      repository.setupMovesFailure = StateError('database chiuso');

      await expectLater(
        service.applySetupMoves(setupMovesDataOf()),
        throwsA(isA<StateError>()),
      );

      expect(setupMoves.current, defaultSetupMovesData);
    });

    test("non tocca l'orientazione", () async {
      await service.applySetupMoves(setupMovesDataOf());

      expect(orientation.current, Orientation.standard);
      expect(repository.preferencesSaveCalls, 0);
    });
  });
}
