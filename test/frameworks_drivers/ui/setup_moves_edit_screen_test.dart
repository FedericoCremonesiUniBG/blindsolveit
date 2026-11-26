import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_edit_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/transcription_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _edgeD = SetupMovesEntry.edgeSetup('D');
const _edgeE = SetupMovesEntry.edgeSetup('E');
const _cornerV = SetupMovesEntry.cornerSetup('V');
const _cornerK = SetupMovesEntry.cornerSetup('K');
const _cornerP = SetupMovesEntry.cornerSetup('P');
const _algorithm = SetupMovesEntry.edgeAlgorithm();

const _defaultKey = ValueKey('setup-edit-default-line');
const _useDefaultKey = ValueKey('setup-edit-use-default');
const _cubeKey = ValueKey('setup-edit-cube');
const _saveKey = ValueKey('setup-edit-save');
const _keyboardTextKey = ValueKey('notation-text');
const _clearKey = ValueKey('notation-clear');
const _startKey = ValueKey('transcription-start');
const _finishKey = ValueKey('transcription-finish');
const _useTextKey = ValueKey('transcription-use');

/// Una schermata da cui si apre la modifica di [entry]; quando la modifica si
/// chiude, [onResult] riceve l'esito con cui si è chiusa.
class _Opener extends StatelessWidget {
  const _Opener({required this.entry, required this.onResult});

  final SetupMovesEntry entry;
  final void Function(SetupMovesSaveResult? result) onResult;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async {
            final navigator = Navigator.of(context);
            final result = await navigator.push(
              MaterialPageRoute<SetupMovesSaveResult>(
                builder: (_) => SetupMovesEditScreen(entry: entry),
              ),
            );
            onResult(result);
          },
          child: const Text('Apri'),
        ),
      ),
    );
  }
}

/// Un deposito il cui salvataggio delle mosse resta in attesa finché non si
/// completa [gate]; [started] conta i salvataggi iniziati.
class _SlowRepository extends FakeUserDataRepository {
  final gate = Completer<void>();
  int started = 0;

  @override
  Future<void> saveSetupMoves(SetupMovesData data) async {
    started++;
    await gate.future;
    await super.saveSetupMoves(data);
  }
}

void main() {
  late FakeUserDataRepository repository;
  late FakeCubeConnection connection;
  late SetupMovesPreference preference;
  late List<SetupMovesSaveResult?> results;

  setUp(() {
    repository = FakeUserDataRepository();
    connection = FakeCubeConnection();
    preference = SetupMovesPreference();
    results = [];
  });

  /// La modifica di [entry] con il deposito e il cubo finti, su uno schermo
  /// alto. Con [viaOpener] la modifica si apre da un'altra schermata, così si
  /// vede con quale esito si chiude.
  Future<void> showEdit(
    WidgetTester tester,
    SetupMovesEntry entry, {
    bool viaOpener = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Toglie la schermata di prima, se c'è: un'altra voce deve ripartire da
    // una tastiera nuova, non da quella già scritta.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          cubeConnectionProvider.overrideWithValue(connection),
          setupMovesPreferenceProvider.overrideWithValue(preference),
        ],
        child: MaterialApp(
          home: viaOpener
              ? _Opener(entry: entry, onResult: results.add)
              : SetupMovesEditScreen(entry: entry),
        ),
      ),
    );
    await tester.pump();
    if (viaOpener) {
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();
    }
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// Scrive con la tastiera della notazione, un tasto dopo l'altro.
  Future<void> type(WidgetTester tester, List<NotationKey> keys) async {
    for (final key in keys) {
      await tapKey(tester, ValueKey('notation-key-${key.name}'));
    }
  }

  /// Il testo che la tastiera mostra.
  String keyboard(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_keyboardTextKey)).data!;

  /// Vero se il pulsante "Salvare" è acceso.
  bool canSave(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(_saveKey)).onPressed != null;

  group('SetupMovesEditScreen: contenuto', () {
    testWidgets('mostra il nome della voce e la spiegazione', (tester) async {
      await showEdit(tester, _edgeL);

      expect(
        find.text(AppStrings.setupMovesEntryLabel(_edgeL)),
        findsOneWidget,
      );
      expect(find.text(AppStrings.setupMovesEditHint), findsOneWidget);
      expect(find.byType(NotationInput), findsOneWidget);
    });

    testWidgets('la tastiera parte dalle mosse in uso', (tester) async {
      preference.replace(
        preference.current.replaced(_edgeL, SetupAlgorithm.parse("R U R'")),
      );

      await showEdit(tester, _edgeL);

      expect(keyboard(tester), "R U R'");
    });

    testWidgets('mostra le mosse di default della voce', (tester) async {
      await showEdit(tester, _edgeL);

      final moves = SetupAlgorithm.parse(defaultEdgeSetups['L']!).toString();
      final line = tester.widget<Text>(find.byKey(_defaultKey)).data;
      expect(line, AppStrings.setupMovesDefaultLine(moves));
    });

    testWidgets('un setup vuoto parte con la tastiera vuota', (tester) async {
      await showEdit(tester, _edgeD);

      expect(keyboard(tester), isEmpty);
      expect(find.text(AppStrings.setupMovesEmptyAllowed), findsOneWidget);
      expect(canSave(tester), isTrue);
    });

    testWidgets("un setup vuoto vale anche per l'angolo V", (tester) async {
      await showEdit(tester, _cornerV);

      expect(keyboard(tester), isEmpty);
      expect(find.text(AppStrings.setupMovesEmptyAllowed), findsOneWidget);
      expect(canSave(tester), isTrue);
    });

    testWidgets('un algoritmo dice che serve una mossa', (tester) async {
      await showEdit(tester, _algorithm);

      expect(find.text(AppStrings.setupMovesEmptyNotAllowed), findsOneWidget);
      expect(find.text(AppStrings.setupMovesEmptyAllowed), findsNothing);
      expect(
        find.text(AppStrings.setupMovesEmptyNotAllowedLetter),
        findsNothing,
      );
    });

    testWidgets('una lettera che non è il bersaglio dice perché', (
      tester,
    ) async {
      for (final entry in [_edgeL, _edgeE, _cornerK, _cornerP]) {
        await showEdit(tester, entry);

        expect(
          find.text(AppStrings.setupMovesEmptyNotAllowedLetter),
          findsOneWidget,
          reason: '$entry',
        );
        expect(find.text(AppStrings.setupMovesEmptyAllowed), findsNothing);
        expect(find.text(AppStrings.setupMovesEmptyNotAllowed), findsNothing);
      }
    });

    testWidgets('il bersaglio non dice che serve una mossa', (tester) async {
      await showEdit(tester, _edgeD);

      expect(
        find.text(AppStrings.setupMovesEmptyNotAllowedLetter),
        findsNothing,
      );
      expect(find.text(AppStrings.setupMovesEmptyNotAllowed), findsNothing);
    });
  });

  group('SetupMovesEditScreen: scrittura', () {
    testWidgets('un algoritmo non si salva vuoto', (tester) async {
      await showEdit(tester, _algorithm);
      expect(canSave(tester), isTrue);

      await tapKey(tester, _clearKey);

      expect(keyboard(tester), isEmpty);
      expect(canSave(tester), isFalse);

      await type(tester, [NotationKey.right]);

      expect(canSave(tester), isTrue);
    });

    testWidgets('il setup del bersaglio si può salvare vuoto', (tester) async {
      for (final entry in [_edgeD, _cornerV]) {
        await showEdit(tester, entry);
        await type(tester, [NotationKey.right]);

        await tapKey(tester, _clearKey);

        expect(keyboard(tester), isEmpty);
        expect(canSave(tester), isTrue, reason: '$entry');
      }
    });

    testWidgets('il setup di un\'altra lettera non si salva vuoto', (
      tester,
    ) async {
      for (final entry in [_edgeL, _edgeE, _cornerK, _cornerP]) {
        await showEdit(tester, entry);
        expect(canSave(tester), isTrue, reason: '$entry');

        await tapKey(tester, _clearKey);

        expect(keyboard(tester), isEmpty);
        expect(canSave(tester), isFalse, reason: '$entry');

        await type(tester, [NotationKey.right]);

        expect(canSave(tester), isTrue, reason: '$entry');
      }
    });

    testWidgets('Usare il predefinito rimette le mosse di default', (
      tester,
    ) async {
      await showEdit(tester, _edgeL);
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right, NotationKey.up]);
      expect(keyboard(tester), 'R U');

      await tapKey(tester, _useDefaultKey);

      final moves = SetupAlgorithm.parse(defaultEdgeSetups['L']!).toString();
      expect(keyboard(tester), moves);
    });

    testWidgets('Usare il predefinito non salva da solo', (tester) async {
      await showEdit(tester, _edgeL);
      await tapKey(tester, _clearKey);

      await tapKey(tester, _useDefaultKey);

      expect(repository.setupMovesSaveCalls, 0);
    });
  });

  group('SetupMovesEditScreen: salvataggio', () {
    testWidgets('Salvare mette le mosse in uso e le salva', (tester) async {
      await showEdit(tester, _edgeL, viaOpener: true);
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right, NotationKey.up]);

      await tapKey(tester, _saveKey);

      expect(preference.current.algorithmOf(_edgeL).toString(), 'R U');
      expect(repository.setupMoves!.algorithmOf(_edgeL).toString(), 'R U');
      expect(repository.setupMovesSaveCalls, 1);
    });

    testWidgets('Salvare chiude la schermata con esito saved', (tester) async {
      await showEdit(tester, _edgeL, viaOpener: true);
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right]);

      await tapKey(tester, _saveKey);

      expect(find.byType(SetupMovesEditScreen), findsNothing);
      expect(results, [SetupMovesSaveResult.saved]);
    });

    testWidgets('se il telefono non salva la chiude con notPersisted', (
      tester,
    ) async {
      repository.setupMovesFailure = StateError('scrittura fallita');
      await showEdit(tester, _edgeL, viaOpener: true);
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right]);

      await tapKey(tester, _saveKey);

      expect(results, [SetupMovesSaveResult.notPersisted]);
      expect(preference.current.algorithmOf(_edgeL).toString(), 'R');
    });

    testWidgets('due tocchi di fila su Salvare salvano una volta sola', (
      tester,
    ) async {
      final slow = _SlowRepository();
      repository = slow;
      await showEdit(tester, _edgeL, viaOpener: true);
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right]);

      // Il salvataggio resta in attesa: la schermata è ancora aperta al
      // secondo tocco, che arriva prima che il pulsante si spenga.
      await tester.tap(find.byKey(_saveKey));
      await tester.tap(find.byKey(_saveKey));
      await tester.pump();

      expect(find.byType(SetupMovesEditScreen), findsOneWidget);
      expect(slow.started, 1);

      slow.gate.complete();
      await tester.pumpAndSettle();

      expect(slow.started, 1);
      expect(results, [SetupMovesSaveResult.saved]);
      expect(find.text('Apri'), findsOneWidget);
    });

    testWidgets('uscire senza salvare non cambia niente', (tester) async {
      await showEdit(tester, _edgeL, viaOpener: true);
      final before = preference.current;
      await tapKey(tester, _clearKey);
      await type(tester, [NotationKey.right]);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(preference.current, before);
      expect(repository.setupMovesSaveCalls, 0);
      expect(results, [null]);
    });
  });

  group('SetupMovesEditScreen: scrivere con il cubo', () {
    /// Connette il cubo finto.
    Future<void> connectCube(WidgetTester tester) async {
      final manager = containerOf(tester).read(connectionManagerProvider);
      await tester.runAsync(() => manager.connect(_cube));
      await tester.pumpAndSettle();
    }

    /// Le mosse di [notation] eseguite sul cubo, a quarti di giro.
    Future<void> userMoves(WidgetTester tester, String notation) async {
      var timestamp = 1000;
      for (final move in quarterTurns(readMoves(notation))) {
        connection.emitMove(TimedMove(move, timestamp));
        timestamp += 100;
        await tester.pump();
        await tester.pump();
      }
    }

    testWidgets('apre la trascrizione con il pulsante per usare il testo', (
      tester,
    ) async {
      await showEdit(tester, _edgeL);

      await tapKey(tester, _cubeKey);
      await connectCube(tester);
      await tapKey(tester, _startKey);
      await userMoves(tester, 'R U');
      await tapKey(tester, _finishKey);

      expect(find.byType(TranscriptionScreen), findsOneWidget);
      expect(find.byKey(_useTextKey), findsOneWidget);
    });

    testWidgets('usare il testo lo mette nella tastiera', (tester) async {
      await showEdit(tester, _edgeL);
      await tapKey(tester, _cubeKey);
      await connectCube(tester);
      await tapKey(tester, _startKey);
      await userMoves(tester, "D2 L'");
      await tapKey(tester, _finishKey);

      await tapKey(tester, _useTextKey);

      expect(find.byType(TranscriptionScreen), findsNothing);
      expect(find.byType(SetupMovesEditScreen), findsOneWidget);
      expect(keyboard(tester), "D2 L'");
    });

    testWidgets('il testo preso dal cubo si può ancora cambiare', (
      tester,
    ) async {
      await showEdit(tester, _edgeL);
      await tapKey(tester, _cubeKey);
      await connectCube(tester);
      await tapKey(tester, _startKey);
      await userMoves(tester, 'R U');
      await tapKey(tester, _finishKey);
      await tapKey(tester, _useTextKey);

      await type(tester, [NotationKey.front]);

      expect(keyboard(tester), 'R U F');
    });

    testWidgets('tornare dalla trascrizione senza usare il testo non cambia', (
      tester,
    ) async {
      await showEdit(tester, _edgeL);
      final before = keyboard(tester);
      await tapKey(tester, _cubeKey);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesEditScreen), findsOneWidget);
      expect(keyboard(tester), before);
    });
  });

  group('SetupMovesEditScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showEdit(tester, _edgeL);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });
}
