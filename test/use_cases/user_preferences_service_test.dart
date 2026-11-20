import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

import '../fixtures/fake_user_data_repository.dart';

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// I dati di default con la setup move degli spigoli della lettera L uguale a
/// quella della lettera R.
SetupMovesData _changed() {
  return defaultSetupMovesData.replaced(
    const SetupMovesEntry.edgeSetup('L'),
    defaultSetupMovesData.algorithmOf(const SetupMovesEntry.edgeSetup('R'))!,
  );
}

void main() {
  late FakeUserDataRepository repository;
  late MethodConfigService methodConfig;
  late OrientationPreference orientation;
  late SetupMovesPreference setupMoves;
  late UserPreferencesService service;

  setUp(() {
    repository = FakeUserDataRepository();
    methodConfig = MethodConfigService();
    orientation = OrientationPreference();
    setupMoves = SetupMovesPreference();
    service = UserPreferencesService(
      repository,
      methodConfig: methodConfig,
      orientation: orientation,
      setupMoves: setupMoves,
    );
  });

  /// Le preferenze salvate con l'orientazione [saved].
  UserPreferences savedWith(Orientation saved) => UserPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: saved,
  );

  group('UserPreferencesService: restore', () {
    test('senza dati salvati lascia i valori di default', () async {
      final complete = await service.restore();

      expect(complete, isTrue);
      expect(orientation.current, Orientation.standard);
      expect(setupMoves.current, defaultSetupMovesData);
    });

    test('legge ogni categoria una volta sola', () async {
      await service.restore();

      expect(repository.preferencesLoadCalls, 1);
      expect(repository.setupMovesLoadCalls, 1);
    });

    test("rimette l'orientazione salvata", () async {
      repository.preferences = savedWith(_yellowTop());

      final complete = await service.restore();

      expect(complete, isTrue);
      expect(orientation.current, _yellowTop());
      expect(setupMoves.current, defaultSetupMovesData);
    });

    test('rimette le setup moves salvate', () async {
      final changed = _changed();
      repository.setupMoves = changed;

      final complete = await service.restore();

      expect(complete, isTrue);
      expect(setupMoves.current, changed);
      expect(orientation.current, Orientation.standard);
    });

    test('rimette tutte e due le categorie', () async {
      final changed = _changed();
      repository.preferences = savedWith(_yellowTop());
      repository.setupMoves = changed;

      await service.restore();

      expect(orientation.current, _yellowTop());
      expect(setupMoves.current, changed);
    });

    test('non scrive nulla nel deposito', () async {
      repository.preferences = savedWith(_yellowTop());
      repository.setupMoves = _changed();

      await service.restore();

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
    });

    test('non cambia il metodo né lo schema in uso', () async {
      final otherMethod = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      repository.preferences = UserPreferences(
        method: otherMethod,
        scheme: LetterScheme.speffz,
        orientation: _yellowTop(),
      );

      await service.restore();

      expect(methodConfig.method, same(Method.oldPochmann));
      expect(methodConfig.scheme, same(LetterScheme.speffz));
    });

    test('preferenze illeggibili, setup moves lette lo stesso', () async {
      final changed = _changed();
      repository.preferencesFailure = StateError('lettura fallita');
      repository.setupMoves = changed;

      final complete = await service.restore();

      expect(complete, isFalse);
      expect(orientation.current, Orientation.standard);
      expect(setupMoves.current, changed);
    });

    test('setup moves illeggibili, preferenze lette lo stesso', () async {
      repository.preferences = savedWith(_yellowTop());
      repository.setupMovesFailure = const FormatException('rovinato');

      final complete = await service.restore();

      expect(complete, isFalse);
      expect(orientation.current, _yellowTop());
      expect(setupMoves.current, defaultSetupMovesData);
    });

    test('se non si legge nulla dà false e non lancia', () async {
      repository.preferencesFailure = StateError('lettura fallita');
      repository.setupMovesFailure = StateError('lettura fallita');

      final complete = await service.restore();

      expect(complete, isFalse);
      expect(orientation.current, Orientation.standard);
      expect(setupMoves.current, defaultSetupMovesData);
    });
  });

  group('UserPreferencesService: savePreferences', () {
    test('salva metodo, schema e orientazione in memoria', () async {
      orientation.choose(_yellowTop());

      await service.savePreferences();

      final saved = repository.preferences!;
      expect(saved.method, same(Method.oldPochmann));
      expect(saved.scheme, same(LetterScheme.speffz));
      expect(saved.orientation, _yellowTop());
      expect(repository.preferencesSaveCalls, 1);
    });

    test('non salva le setup moves', () async {
      setupMoves.replace(_changed());

      await service.savePreferences();

      expect(repository.setupMovesSaveCalls, 0);
      expect(repository.setupMoves, isNull);
    });

    test("un salvataggio dopo l'altro lascia l'ultimo", () async {
      orientation.choose(_yellowTop());
      await service.savePreferences();
      orientation.choose(Orientation.standard);

      await service.savePreferences();

      expect(repository.preferences!.orientation, Orientation.standard);
      expect(repository.preferencesSaveCalls, 2);
    });

    test("se il deposito fallisce lancia l'errore", () async {
      repository.preferencesFailure = StateError('scrittura fallita');
      orientation.choose(_yellowTop());

      await expectLater(service.savePreferences(), throwsStateError);

      expect(orientation.current, _yellowTop());
    });
  });

  group('UserPreferencesService: saveSetupMoves', () {
    test('salva le setup moves in memoria', () async {
      final changed = _changed();
      setupMoves.replace(changed);

      await service.saveSetupMoves();

      expect(repository.setupMoves, changed);
      expect(repository.setupMovesSaveCalls, 1);
    });

    test('senza modifiche salva quelle di default', () async {
      await service.saveSetupMoves();

      expect(repository.setupMoves, defaultSetupMovesData);
    });

    test('non salva le preferenze', () async {
      orientation.choose(_yellowTop());

      await service.saveSetupMoves();

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.preferences, isNull);
    });

    test("se il deposito fallisce lancia l'errore", () async {
      final changed = _changed();
      repository.setupMovesFailure = StateError('scrittura fallita');
      setupMoves.replace(changed);

      await expectLater(service.saveSetupMoves(), throwsStateError);

      expect(setupMoves.current, changed);
    });

    test('quello che si salva si rimette con restore', () async {
      final changed = _changed();
      setupMoves.replace(changed);
      orientation.choose(_yellowTop());
      await service.saveSetupMoves();
      await service.savePreferences();
      final freshOrientation = OrientationPreference();
      final freshSetupMoves = SetupMovesPreference();
      final fresh = UserPreferencesService(
        repository,
        methodConfig: MethodConfigService(),
        orientation: freshOrientation,
        setupMoves: freshSetupMoves,
      );

      await fresh.restore();

      expect(freshOrientation.current, _yellowTop());
      expect(freshSetupMoves.current, changed);
    });
  });
}
