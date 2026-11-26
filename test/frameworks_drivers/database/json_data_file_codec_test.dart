import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/database/json_data_file_codec.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

import '../../fixtures/review_attempts.dart';
import '../../fixtures/setup_moves_data_of.dart';

const _codec = JsonDataFileCodec();

final _yellowTop = Orientation.fromTopAndFront(
  top: Face.down,
  front: Face.front,
);

UserPreferences _preferences([
  Orientation orientation = Orientation.standard,
]) => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation,
);

SetupMovesData _smallSetupMoves() => setupMovesDataOf(
  edgeSetups: {'L': "L'", 'D': ''},
  edgeShortcuts: {
    'A': ['F U F'],
  },
  edgeAlgorithm: "R U R' U'",
  parity: ['R U2'],
);

WordAssociations _associations() => WordAssociations({
  LetterPair('W', 'F'): 'Wi-Fi',
  LetterPair('E', 'F'): 'Elefante: grande',
});

/// Un tentativo di prova con le [setupMoves] e l'[orientation] dati.
Attempt _attempt({
  SetupMovesData? setupMoves,
  Orientation orientation = Orientation.standard,
  String moves = reviewMoves,
}) {
  final base = reviewAttempt(moves: moves, orientation: orientation);
  return Attempt(
    scramble: base.scramble,
    preferences: AttemptPreferences(
      method: Method.oldPochmann,
      scheme: LetterScheme.speffz,
      orientation: orientation,
      setupMoves: setupMoves,
    ),
    moves: base.moves,
    memoStartedAt: base.memoStartedAt,
    executionStartedAt: base.executionStartedAt,
    endedAt: base.endedAt,
  );
}

SavedAttempt _solve({
  Attempt? attempt,
  DateTime? savedAt,
  Outcome outcome = Outcome.success,
  String note = '',
  Set<ErrorCause> causes = const {},
}) => reviewSaved(
  attempt: attempt,
  savedAt: savedAt,
  outcome: outcome,
  note: note,
  userCauses: causes,
);

/// Il documento JSON scritto per [package], modificabile dai test.
Map<String, Object?> _document(DataPackage package) =>
    jsonDecode(_codec.encode(package)) as Map<String, Object?>;

String _text(Map<String, Object?> document) => jsonEncode(document);

Map<String, Object?> _data(Map<String, Object?> document) =>
    document['data']! as Map<String, Object?>;

/// La solve in posizione [index] del documento di esportazione delle solve.
Map<String, Object?> _solveAt(Map<String, Object?> document, [int index = 0]) =>
    (_data(document)['solves']! as List<Object?>)[index]!
        as Map<String, Object?>;

DataPackage _decode(DataCategory category, Map<String, Object?> document) =>
    _codec.decode(category, _text(document));

Matcher _formatErrorWith(String part) => throwsA(
  isA<FormatException>().having(
    (error) => error.message,
    'message',
    contains(part),
  ),
);

void _expectSameSolve(SavedAttempt actual, SavedAttempt expected) {
  expect(actual.savedAt, expected.savedAt);
  expect(actual.attempt.scramble, expected.attempt.scramble);
  expect(actual.attempt.preferences, expected.attempt.preferences);
  expect(actual.attempt.moves, expected.attempt.moves);
  expect(actual.attempt.memoStartedAt, expected.attempt.memoStartedAt);
  expect(
    actual.attempt.executionStartedAt,
    expected.attempt.executionStartedAt,
  );
  expect(actual.attempt.endedAt, expected.attempt.endedAt);
  expect(actual.outcome, expected.outcome);
  expect(actual.note, expected.note);
  expect(actual.userCauses, expected.userCauses);
}

void main() {
  group('JsonDataFileCodec: intestazione', () {
    final packages = <DataCategory, DataPackage>{
      DataCategory.solves: SolvesPackage([_solve()]),
      DataCategory.preferences: PreferencesPackage(_preferences()),
      DataCategory.setupMoves: SetupMovesPackage(_smallSetupMoves()),
      DataCategory.associations: AssociationsPackage(_associations()),
    };

    for (final MapEntry(key: category, value: package) in packages.entries) {
      test('il file di ${category.key} ha app, categoria e versione', () {
        final document = _document(package);

        expect(document['app'], 'BlindSolveIT');
        expect(document['category'], category.key);
        expect(document['version'], 1);
        expect(document['data'], isA<Map<String, Object?>>());
      });
    }

    test("le voci dell'intestazione vengono prima dei dati", () {
      final document = _document(packages[DataCategory.preferences]!);

      expect(document.keys, ['app', 'category', 'version', 'data']);
    });

    test('il testo è un JSON con le righe rientrate', () {
      final text = _codec.encode(packages[DataCategory.preferences]!);

      expect(text, contains('\n  "app": "BlindSolveIT"'));
    });

    test('la versione del formato è 1', () {
      expect(JsonDataFileCodec.formatVersion, 1);
      expect(JsonDataFileCodec.appName, 'BlindSolveIT');
    });
  });

  group('JsonDataFileCodec: preferenze', () {
    test('i dati hanno metodo, schema e orientazione nei formati del DB', () {
      final data = _data(_document(PreferencesPackage(_preferences())));

      expect(data, {
        'method': 'old_pochmann',
        'letterScheme': 'speffz',
        'orientation': 'U-F',
      });
    });

    test('le preferenze si rileggono uguali', () {
      final text = _codec.encode(PreferencesPackage(_preferences()));

      final package = _codec.decode(DataCategory.preferences, text);

      expect(package, isA<PreferencesPackage>());
      expect((package as PreferencesPackage).preferences, _preferences());
    });

    test("un'orientazione diversa dallo standard si rilegge", () {
      final text = _codec.encode(PreferencesPackage(_preferences(_yellowTop)));

      final package = _codec.decode(DataCategory.preferences, text);

      expect(
        (package as PreferencesPackage).preferences,
        _preferences(_yellowTop),
      );
    });

    test('un metodo sconosciuto non si legge', () {
      final document = _document(PreferencesPackage(_preferences()));
      _data(document)['method'] = 'roux';

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('uno schema sconosciuto non si legge', () {
      final document = _document(PreferencesPackage(_preferences()));
      _data(document)['letterScheme'] = 'altro';

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test("un'orientazione non valida non si legge", () {
      final document = _document(PreferencesPackage(_preferences()));
      _data(document)['orientation'] = 'U-D';

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    for (final key in ['method', 'letterScheme', 'orientation']) {
      test('senza $key le preferenze non si leggono', () {
        final document = _document(PreferencesPackage(_preferences()));
        _data(document).remove(key);

        expect(
          () => _decode(DataCategory.preferences, document),
          _formatErrorWith(key),
        );
      });
    }

    test('un dato che non è un testo non si legge', () {
      final document = _document(PreferencesPackage(_preferences()));
      _data(document)['method'] = 3;

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });
  });

  group('JsonDataFileCodec: setup moves e algoritmi', () {
    test('i dati sono le righe del testo del database', () {
      final data = _data(_document(SetupMovesPackage(_smallSetupMoves())));

      expect(data['lines'], [
        'edge_setup D:',
        "edge_setup L: L'",
        'edge_shortcut A: F U F',
        "edge_algorithm: R U R' U'",
        'corner_algorithm:',
        'parity: R U2',
      ]);
    });

    test('i dati si rileggono uguali', () {
      final text = _codec.encode(SetupMovesPackage(_smallSetupMoves()));

      final package = _codec.decode(DataCategory.setupMoves, text);

      expect((package as SetupMovesPackage).data, _smallSetupMoves());
    });

    test('i dati di default si rileggono uguali', () {
      final text = _codec.encode(SetupMovesPackage(defaultSetupMovesData));

      final package = _codec.decode(DataCategory.setupMoves, text);

      expect((package as SetupMovesPackage).data, defaultSetupMovesData);
    });

    test('le righe che non sono un elenco non si leggono', () {
      final document = _document(SetupMovesPackage(_smallSetupMoves()));
      _data(document)['lines'] = 'edge_algorithm: R';

      expect(
        () => _decode(DataCategory.setupMoves, document),
        throwsFormatException,
      );
    });

    test('senza le righe i dati non si leggono', () {
      final document = _document(SetupMovesPackage(_smallSetupMoves()));
      _data(document).remove('lines');

      expect(
        () => _decode(DataCategory.setupMoves, document),
        throwsFormatException,
      );
    });

    test('una riga che non è un testo non si legge', () {
      final document = _document(SetupMovesPackage(_smallSetupMoves()));
      _data(document)['lines'] = [3];

      expect(
        () => _decode(DataCategory.setupMoves, document),
        throwsFormatException,
      );
    });

    test('una riga senza i due punti non si legge', () {
      final document = _document(SetupMovesPackage(_smallSetupMoves()));
      (_data(document)['lines']! as List<Object?>).add('parity R U');

      expect(
        () => _decode(DataCategory.setupMoves, document),
        throwsFormatException,
      );
    });

    test('senza algoritmi di parità i dati non si leggono', () {
      final document = _document(SetupMovesPackage(_smallSetupMoves()));
      _data(document)['lines'] = ['edge_algorithm: R U', 'corner_algorithm: R'];

      expect(
        () => _decode(DataCategory.setupMoves, document),
        throwsFormatException,
      );
    });
  });

  group('JsonDataFileCodec: associazioni', () {
    test('i dati sono le righe del testo del database', () {
      final data = _data(_document(AssociationsPackage(_associations())));

      expect(data['lines'], ['EF: Elefante: grande', 'WF: Wi-Fi']);
    });

    test('le associazioni si rileggono uguali', () {
      final text = _codec.encode(AssociationsPackage(_associations()));

      final package = _codec.decode(DataCategory.associations, text);

      expect((package as AssociationsPackage).associations, _associations());
    });

    test('senza associazioni le righe sono un elenco vuoto', () {
      final data = _data(
        _document(AssociationsPackage(WordAssociations.empty)),
      );

      expect(data['lines'], isEmpty);
    });

    test('un elenco vuoto si rilegge come nessuna associazione', () {
      final text = _codec.encode(AssociationsPackage(WordAssociations.empty));

      final package = _codec.decode(DataCategory.associations, text);

      expect(
        (package as AssociationsPackage).associations,
        WordAssociations.empty,
      );
    });

    test('una coppia che non è di due lettere non si legge', () {
      final document = _document(AssociationsPackage(_associations()));
      _data(document)['lines'] = ['W1: Wi-Fi'];

      expect(
        () => _decode(DataCategory.associations, document),
        throwsFormatException,
      );
    });

    test('una coppia ripetuta non si legge', () {
      final document = _document(AssociationsPackage(_associations()));
      _data(document)['lines'] = ['WF: Wi-Fi', 'WF: Wifi'];

      expect(
        () => _decode(DataCategory.associations, document),
        throwsFormatException,
      );
    });

    test('una parola troppo lunga non si legge', () {
      final document = _document(AssociationsPackage(_associations()));
      _data(document)['lines'] = ['WF: ${'a' * 41}'];

      expect(
        () => _decode(DataCategory.associations, document),
        throwsFormatException,
      );
    });

    test('le righe che non sono un elenco non si leggono', () {
      final document = _document(AssociationsPackage(_associations()));
      _data(document)['lines'] = {'WF': 'Wi-Fi'};

      expect(
        () => _decode(DataCategory.associations, document),
        throwsFormatException,
      );
    });
  });

  group('JsonDataFileCodec: solve scrittura', () {
    test('una solve ha tutti i suoi campi', () {
      final solve = _solve(
        attempt: _attempt(setupMoves: _smallSetupMoves()),
        savedAt: DateTime.utc(2026, 11, 12, 10, 30),
        outcome: Outcome.plusTwo,
        note: 'Troppo lenta',
        causes: {ErrorCause.recall, ErrorCause.memo},
      );

      final written = _solveAt(_document(SolvesPackage([solve])));

      expect(written, {
        'savedAt': DateTime.utc(2026, 11, 12, 10, 30).millisecondsSinceEpoch,
        'scramble': "R U' F2",
        'method': 'old_pochmann',
        'letterScheme': 'speffz',
        'orientation': 'U-F',
        'setupMoves': 0,
        'memoStartedAt': 1300,
        'executionStartedAt': 2000,
        'endedAt': 12500,
        'outcome': 'plusTwo',
        'note': 'Troppo lenta',
        'causes': ['memo', 'recall'],
        'moves': "U@2000 R@2100 U'@2900 F@12000",
      });
    });

    test('senza setup moves il campo è null, senza cause è vuoto', () {
      final written = _solveAt(_document(SolvesPackage([_solve()])));

      expect(written['setupMoves'], isNull);
      expect(written['causes'], isEmpty);
      expect(written['note'], '');
    });

    test('il campo di una causa sola, quello di prima, non si scrive più', () {
      final solve = _solve(causes: {ErrorCause.recall});

      final written = _solveAt(_document(SolvesPackage([solve])));

      expect(written.containsKey('cause'), isFalse);
      expect(written['causes'], ['recall']);
    });

    test("le cause si scrivono nell'ordine dell'enumerazione", () {
      final solve = _solve(
        causes: {for (final cause in ErrorCause.values.reversed) cause},
      );

      final written = _solveAt(_document(SolvesPackage([solve])));

      expect(written['causes'], [
        for (final cause in ErrorCause.values) cause.name,
      ]);
    });

    test("senza mosse l'esecuzione non è cominciata", () {
      final solve = _solve(attempt: _attempt(moves: ''));

      final written = _solveAt(_document(SolvesPackage([solve])));

      expect(written['moves'], '');
      expect(written['executionStartedAt'], isNull);
    });

    test("l'id non si scrive", () {
      final written = _solveAt(_document(SolvesPackage([_solve()])));

      expect(written.containsKey('id'), isFalse);
    });

    test('le setup moves uguali si scrivono una volta sola', () {
      final solves = [
        _solve(attempt: _attempt(setupMoves: _smallSetupMoves())),
        _solve(attempt: _attempt(setupMoves: _smallSetupMoves())),
        _solve(),
      ];

      final data = _data(_document(SolvesPackage(solves)));

      expect(data['setupMovesSets'], hasLength(1));
      final written = (data['solves']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect([for (final solve in written) solve['setupMoves']], [0, 0, null]);
    });

    test('le setup moves diverse si scrivono in insiemi diversi', () {
      final solves = [
        _solve(attempt: _attempt(setupMoves: _smallSetupMoves())),
        _solve(attempt: _attempt(setupMoves: defaultSetupMovesData)),
      ];

      final data = _data(_document(SolvesPackage(solves)));

      expect(data['setupMovesSets'], hasLength(2));
      final written = (data['solves']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect([for (final solve in written) solve['setupMoves']], [0, 1]);
    });

    test('senza solve i due elenchi sono vuoti', () {
      final data = _data(_document(SolvesPackage(const [])));

      expect(data['solves'], isEmpty);
      expect(data['setupMovesSets'], isEmpty);
    });

    test("l'istante di salvataggio si scrive in millisecondi UTC", () {
      final solve = _solve(
        savedAt: DateTime.parse('2026-11-12T11:30:00+01:00'),
      );

      final written = _solveAt(_document(SolvesPackage([solve])));

      expect(
        written['savedAt'],
        DateTime.utc(2026, 11, 12, 10, 30).millisecondsSinceEpoch,
      );
    });
  });

  group('JsonDataFileCodec: solve lettura', () {
    SolvesPackage roundTrip(List<SavedAttempt> solves) {
      final text = _codec.encode(SolvesPackage(solves));
      return _codec.decode(DataCategory.solves, text) as SolvesPackage;
    }

    test('una solve completa si rilegge uguale', () {
      final solve = _solve(
        attempt: _attempt(
          setupMoves: _smallSetupMoves(),
          orientation: _yellowTop,
        ),
        savedAt: DateTime.utc(2026, 11, 12, 10, 30, 15, 250),
        outcome: Outcome.dnf,
        note: 'Ho dimenticato la parità',
        causes: {ErrorCause.recall, ErrorCause.parityError},
      );

      final read = roundTrip([solve]);

      expect(read.solves, hasLength(1));
      _expectSameSolve(read.solves.single, solve);
    });

    test('una solve senza setup moves né nota si rilegge uguale', () {
      final solve = _solve();

      final read = roundTrip([solve]);

      _expectSameSolve(read.solves.single, solve);
      expect(read.solves.single.attempt.preferences.setupMoves, isNull);
    });

    test('una solve senza mosse si rilegge uguale', () {
      final solve = _solve(attempt: _attempt(moves: ''));

      final read = roundTrip([solve]);

      _expectSameSolve(read.solves.single, solve);
      expect(read.solves.single.attempt.executionStartedAt, isNull);
    });

    test("le solve restano nell'ordine del file", () {
      final solves = [
        _solve(savedAt: DateTime.utc(2026, 11, 1), note: 'prima'),
        _solve(savedAt: DateTime.utc(2026, 11, 2), note: 'seconda'),
        _solve(savedAt: DateTime.utc(2026, 11, 3), note: 'terza'),
      ];

      final read = roundTrip(solves);

      expect(
        [for (final solve in read.solves) solve.note],
        ['prima', 'seconda', 'terza'],
      );
    });

    test('le setup moves di ogni solve tornano al loro posto', () {
      final solves = [
        _solve(attempt: _attempt(setupMoves: _smallSetupMoves())),
        _solve(attempt: _attempt(setupMoves: defaultSetupMovesData)),
        _solve(attempt: _attempt(setupMoves: _smallSetupMoves())),
      ];

      final read = roundTrip(solves);

      expect(read.solves[0].attempt.preferences.setupMoves, _smallSetupMoves());
      expect(
        read.solves[1].attempt.preferences.setupMoves,
        defaultSetupMovesData,
      );
      expect(read.solves[2].attempt.preferences.setupMoves, _smallSetupMoves());
    });

    test("l'id delle solve lette è 0: lo dà il deposito", () {
      final read = roundTrip([_solve(), _solve()]);

      expect([for (final solve in read.solves) solve.id], [0, 0]);
    });

    test("l'istante di salvataggio si rilegge in UTC", () {
      final read = roundTrip([_solve(savedAt: DateTime.utc(2026, 11, 12, 10))]);

      expect(read.solves.single.savedAt.isUtc, isTrue);
    });

    test('senza solve si legge un elenco vuoto', () {
      expect(roundTrip(const []).solves, isEmpty);
    });

    test('un indice di setup moves fuori elenco non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['setupMoves'] = 0;

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('Setup moves inesistenti'),
      );
    });

    test('un indice di setup moves negativo non si legge', () {
      final solve = _solve(attempt: _attempt(setupMoves: _smallSetupMoves()));
      final document = _document(SolvesPackage([solve]));
      _solveAt(document)['setupMoves'] = -1;

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('Setup moves inesistenti'),
      );
    });

    test('una mossa senza istante non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['moves'] = 'U@2000 R';

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('istante'),
      );
    });

    test('un istante che non è un numero non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['moves'] = 'U@presto';

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('istante'),
      );
    });

    test('una mossa non valida non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['moves'] = 'X@2000';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('uno scramble non valido non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['scramble'] = 'R U Q';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('istanti fuori ordine fanno una solve non coerente', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['endedAt'] = 100;

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('Solve non coerente'),
      );
    });

    test("un'esecuzione senza mosse ma con un istante non è coerente", () {
      final solve = _solve(attempt: _attempt(moves: ''));
      final document = _document(SolvesPackage([solve]));
      _solveAt(document)['executionStartedAt'] = 2000;

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('Solve non coerente'),
      );
    });

    test('un esito sconosciuto non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['outcome'] = 'perfetto';

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('Esito sconosciuto'),
      );
    });

    test('tutte e sette le cause insieme si rileggono', () {
      final solve = _solve(causes: ErrorCause.values.toSet());

      final read = roundTrip([solve]);

      _expectSameSolve(read.solves.single, solve);
    });

    test('un file di prima, con una causa sola, si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)
        ..remove('causes')
        ..['cause'] = 'recall';

      final read = _decode(DataCategory.solves, document) as SolvesPackage;

      expect(read.solves.single.userCauses, {ErrorCause.recall});
    });

    test('un file di prima, senza causa o con la causa null, si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      final solve = _solveAt(document)..remove('causes');

      final absent = _decode(DataCategory.solves, document) as SolvesPackage;
      solve['cause'] = null;
      final nulled = _decode(DataCategory.solves, document) as SolvesPackage;

      expect(absent.solves.single.userCauses, isEmpty);
      expect(nulled.solves.single.userCauses, isEmpty);
    });

    test('se ci sono le cause, quella di prima non conta', () {
      final document = _document(
        SolvesPackage([
          _solve(causes: {ErrorCause.memo}),
        ]),
      );
      _solveAt(document)['cause'] = 'recall';

      final read = _decode(DataCategory.solves, document) as SolvesPackage;

      expect(read.solves.single.userCauses, {ErrorCause.memo});
    });

    test('una causa ripetuta nell\'elenco conta una volta', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['causes'] = ['memo', 'memo', 'recall'];

      final read = _decode(DataCategory.solves, document) as SolvesPackage;

      expect(read.solves.single.userCauses, {
        ErrorCause.memo,
        ErrorCause.recall,
      });
    });

    test('una causa sconosciuta, nel campo di prima, non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)
        ..remove('causes')
        ..['cause'] = 'sfortuna';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('una causa sconosciuta nell\'elenco delle cause non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['causes'] = ['memo', 'sfortuna'];

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('una voce delle cause che non è un testo non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['causes'] = ['memo', 5];

      expect(
        () => _decode(DataCategory.solves, document),
        _formatErrorWith('causes'),
      );
    });

    test('le cause che non sono un elenco non si leggono', () {
      for (final value in <Object?>[
        'memo',
        5,
        null,
        {'memo': true},
      ]) {
        final document = _document(SolvesPackage([_solve()]));
        _solveAt(document)['causes'] = value;

        expect(
          () => _decode(DataCategory.solves, document),
          throwsFormatException,
          reason: '$value',
        );
      }
    });

    for (final key in [
      'savedAt',
      'scramble',
      'method',
      'letterScheme',
      'orientation',
      'memoStartedAt',
      'endedAt',
      'outcome',
      'note',
      'moves',
    ]) {
      test('senza $key la solve non si legge', () {
        final document = _document(SolvesPackage([_solve()]));
        _solveAt(document).remove(key);

        expect(
          () => _decode(DataCategory.solves, document),
          _formatErrorWith(key),
        );
      });
    }

    test('un istante che è un testo non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['savedAt'] = '2026-11-12';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test("l'inizio dell'esecuzione che è un testo non si legge", () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['executionStartedAt'] = 'subito';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('una causa che non è un testo, nel campo di prima, non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)
        ..remove('causes')
        ..['cause'] = 5;

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('le solve che non sono un elenco non si leggono', () {
      final document = _document(SolvesPackage([_solve()]));
      _data(document)['solves'] = 'molte';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('una solve che non è un oggetto non si legge', () {
      final document = _document(SolvesPackage([_solve()]));
      _data(document)['solves'] = [4];

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test("senza l'elenco delle setup moves le solve non si leggono", () {
      final document = _document(SolvesPackage([_solve()]));
      _data(document).remove('setupMovesSets');

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });

    test('una sola solve rovinata fa rifiutare tutto il file', () {
      final document = _document(SolvesPackage([_solve(), _solve()]));
      _solveAt(document, 1)['outcome'] = 'perfetto';

      expect(
        () => _decode(DataCategory.solves, document),
        throwsFormatException,
      );
    });
  });

  group('JsonDataFileCodec: lettura del file', () {
    Map<String, Object?> valid() =>
        _document(PreferencesPackage(_preferences()));

    test('un testo che non è JSON non si legge', () {
      expect(
        () => _codec.decode(DataCategory.preferences, 'non sono json'),
        _formatErrorWith('JSON'),
      );
    });

    test('un testo vuoto non si legge', () {
      expect(
        () => _codec.decode(DataCategory.preferences, ''),
        throwsFormatException,
      );
    });

    test('un JSON che non è un oggetto non si legge', () {
      expect(
        () => _codec.decode(DataCategory.preferences, '[1, 2]'),
        throwsFormatException,
      );
    });

    test("un file di un'altra app non si legge", () {
      final document = valid()..['app'] = 'AltraApp';

      expect(
        () => _decode(DataCategory.preferences, document),
        _formatErrorWith('esportazione di BlindSolveIT'),
      );
    });

    test("un file senza il nome dell'app non si legge", () {
      final document = valid()..remove('app');

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    for (final category in DataCategory.values) {
      if (category == DataCategory.preferences) {
        continue;
      }
      test('il file di ${category.key} non si legge come preferenze', () {
        final package = switch (category) {
          DataCategory.solves => SolvesPackage([_solve()]),
          DataCategory.setupMoves => SetupMovesPackage(_smallSetupMoves()),
          _ => AssociationsPackage(_associations()),
        };
        final text = _codec.encode(package);

        expect(
          () => _codec.decode(DataCategory.preferences, text),
          _formatErrorWith("un'altra categoria"),
        );
      });
    }

    test('un file senza categoria non si legge', () {
      final document = valid()..remove('category');

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('una versione più nuova non si legge', () {
      final document = valid()..['version'] = 2;

      expect(
        () => _decode(DataCategory.preferences, document),
        _formatErrorWith('Versione del file non supportata: 2'),
      );
    });

    test('una versione scritta come testo non si legge', () {
      final document = valid()..['version'] = '1';

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('un file senza versione non si legge', () {
      final document = valid()..remove('version');

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('un file senza dati non si legge', () {
      final document = valid()..remove('data');

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('dati che non sono un oggetto non si leggono', () {
      final document = valid()..['data'] = 'niente';

      expect(
        () => _decode(DataCategory.preferences, document),
        throwsFormatException,
      );
    });

    test('il segno di inizio file di certi editor si ignora', () {
      final text = '﻿${_codec.encode(PreferencesPackage(_preferences()))}';

      final package = _codec.decode(DataCategory.preferences, text);

      expect((package as PreferencesPackage).preferences, _preferences());
    });

    test('le voci in più nel file si ignorano', () {
      final document = valid()
        ..['exportedBy'] = 'prova'
        ..['extra'] = [1, 2, 3];

      final package = _decode(DataCategory.preferences, document);

      expect((package as PreferencesPackage).preferences, _preferences());
    });

    test('un file rifiutato non lancia altro che FormatException', () {
      // Ogni errore di lettura è un FormatException: chi legge il file lo
      // mostra all'utente, senza dover conoscere altri tipi di errore.
      final document = _document(SolvesPackage([_solve()]));
      _solveAt(document)['endedAt'] = 100;

      Object? thrown;
      try {
        _decode(DataCategory.solves, document);
      } on Object catch (error) {
        thrown = error;
      }

      expect(thrown, isA<FormatException>());
    });
  });
}
