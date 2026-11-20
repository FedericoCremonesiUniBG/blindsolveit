import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _shortcutA = SetupMovesEntry.edgeShortcut('A', 0);
const _parity = SetupMovesEntry.parityAlgorithm(0);

const _scoreKey = ValueKey('setup-exercise-score');
const _questionKey = ValueKey('setup-exercise-question');
const _noticeKey = ValueKey('setup-exercise-cube-notice');
const _holdKey = ValueKey('setup-exercise-hold');
const _countKey = ValueKey('setup-exercise-count');
const _performedKey = ValueKey('setup-exercise-performed');
const _checkKey = ValueKey('setup-exercise-check');
const _retryKey = ValueKey('setup-exercise-retry');
const _revealKey = ValueKey('setup-exercise-reveal');
const _resultKey = ValueKey('setup-exercise-result');
const _expectedKey = ValueKey('setup-exercise-expected');
const _nextKey = ValueKey('setup-exercise-next');
const _noneKey = ValueKey('setup-exercise-none');

/// Una sequenza scritta con una wide, e ciò che il cubo comunica eseguendola.
const _wide = "Uw R U R' U' Uw'";
const _wideOnCube = "D B U B' U' D'";

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late SetupMovesPreference preference;
  late SetupMovesExercise exercise;
  late SetupMovesExercisePresenter presenter;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    addTearDown(manager.dispose);
    preference = SetupMovesPreference();
    // La voce che l'esercizio chiede per prima ha due mosse facili da
    // eseguire.
    preference.replace(
      preference.current.replaced(_edgeL, SetupAlgorithm.parse('R U')),
    );
  });

  Future<void> connectCube(WidgetTester tester) async {
    await tester.runAsync(() => manager.connect(_cube));
    await tester.pumpAndSettle();
  }

  /// L'esercizio che chiede per prima la voce [first] e poi, a ogni domanda,
  /// la prima voce possibile diversa dalla precedente. Con [connected] il
  /// cubo finto è già connesso.
  Future<void> showExercise(
    WidgetTester tester, {
    SetupMovesEntry first = _edgeL,
    Orientation orientation = Orientation.standard,
    bool connected = true,
  }) async {
    var calls = 0;
    exercise = SetupMovesExercise(
      manager,
      () => preference.current,
      initialOrientation: orientation,
      nextInt: (max) {
        calls++;
        if (calls > 1) {
          return 0;
        }
        final questions = SetupMovesExercise.questionsOf(preference.current);
        return questions.indexWhere((question) => question.entry == first);
      },
    );
    presenter = SetupMovesExercisePresenter(exercise);
    addTearDown(exercise.dispose);
    addTearDown(presenter.dispose);
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          setupMovesExercisePresenterProvider.overrideWithValue(presenter),
        ],
        child: const MaterialApp(home: SetupMovesExerciseScreen()),
      ),
    );
    await tester.pump();
    if (connected) {
      await connectCube(tester);
    }
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// Le [moves] del cubo eseguite una dopo l'altra, a quarti di giro.
  Future<void> performCube(WidgetTester tester, Iterable<Move> moves) async {
    var timestamp = 1000;
    for (final move in quarterTurns(moves)) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await tester.pump();
      await tester.pump();
    }
  }

  /// Le mosse di [notation] (solo mosse di faccia) eseguite sul cubo.
  Future<void> perform(WidgetTester tester, String notation) =>
      performCube(tester, readMoves(notation));

  /// Le mosse del cubo per la [notation] scritta, con il cubo tenuto come
  /// nello standard.
  List<Move> onCube(String notation) =>
      SetupAlgorithm.parse(notation).toMoveSequence().cubeMoves;

  /// Il testo di un widget trovato con la chiave [key].
  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  /// Vero se il pulsante con la chiave [key] è acceso.
  bool isOn(WidgetTester tester, Key key) =>
      tester.widget<ButtonStyleButton>(find.byKey(key)).onPressed != null;

  group('SetupMovesExerciseScreen: domanda', () {
    testWidgets('mostra il titolo, il punteggio e la domanda', (tester) async {
      await showExercise(tester);

      expect(find.text(AppStrings.setupExerciseTitle), findsOneWidget);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 0));
      expect(find.text(AppStrings.setupExercisePrompt), findsOneWidget);
      expect(
        textOf(tester, _questionKey),
        AppStrings.setupExerciseLabel(_edgeL),
      );
    });

    testWidgets('dice come tenere il cubo', (tester) async {
      await showExercise(tester);

      final standard = orientationLabel(Orientation.standard);
      expect(textOf(tester, _holdKey), AppStrings.setupExerciseHold(standard));
    });

    testWidgets('dice la presa scelta, se non è lo standard', (tester) async {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      await showExercise(tester, orientation: yellowTop);

      final label = orientationLabel(yellowTop);
      expect(textOf(tester, _holdKey), AppStrings.setupExerciseHold(label));
    });

    testWidgets('a domanda aperta aspetta le mosse del cubo', (tester) async {
      await showExercise(tester);

      expect(find.text(AppStrings.setupExerciseWaiting), findsOneWidget);
      expect(textOf(tester, _countKey), '0 mosse');
      expect(find.byKey(_performedKey), findsNothing);
      expect(isOn(tester, _checkKey), isFalse);
      expect(isOn(tester, _retryKey), isFalse);
      expect(isOn(tester, _revealKey), isTrue);
      expect(find.byKey(_resultKey), findsNothing);
      expect(find.byKey(_expectedKey), findsNothing);
    });

    testWidgets('senza tastiera: si risponde con il cubo', (tester) async {
      await showExercise(tester);

      expect(find.byType(NotationInput), findsNothing);
    });

    testWidgets('senza il cubo connesso lo avvisa', (tester) async {
      await showExercise(tester, connected: false);

      expect(find.byKey(_noticeKey), findsOneWidget);
      expect(
        find.text(AppStrings.setupExerciseCubeNotConnected),
        findsOneWidget,
      );
    });

    testWidgets('con il cubo connesso non avvisa', (tester) async {
      await showExercise(tester);

      expect(find.byKey(_noticeKey), findsNothing);
    });

    testWidgets('connettendo il cubo la nota sparisce', (tester) async {
      await showExercise(tester, connected: false);

      await connectCube(tester);

      expect(find.byKey(_noticeKey), findsNothing);
    });

    testWidgets('le mosse eseguite compaiono man mano', (tester) async {
      await showExercise(tester);

      await perform(tester, 'R');
      expect(textOf(tester, _performedKey), 'R');
      await perform(tester, 'U');

      expect(textOf(tester, _performedKey), 'R U');
      expect(textOf(tester, _countKey), '2 mosse');
      expect(find.text(AppStrings.setupExerciseWaiting), findsNothing);
      expect(isOn(tester, _checkKey), isTrue);
      expect(isOn(tester, _retryKey), isTrue);
    });

    testWidgets('si scrivono con i nomi di chi tiene il cubo', (tester) async {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      await showExercise(tester, orientation: yellowTop);

      await perform(tester, 'R U');

      expect(textOf(tester, _performedKey), 'L D');
    });

    testWidgets('Ricominciare toglie le mosse e riaspetta', (tester) async {
      await showExercise(tester);
      await perform(tester, 'R U');

      await tapKey(tester, _retryKey);

      expect(find.byKey(_performedKey), findsNothing);
      expect(find.text(AppStrings.setupExerciseWaiting), findsOneWidget);
      expect(isOn(tester, _checkKey), isFalse);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 0));
    });
  });

  group('SetupMovesExerciseScreen: controllo', () {
    testWidgets('le mosse giuste dicono giusto e mostrano le mosse', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'R U');

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(textOf(tester, _expectedKey), AppStrings.setupExerciseHeading(1));
      expect(textOf(tester, setupExerciseExpectedLineKey(0)), 'R U');
      expect(
        textOf(tester, _performedKey),
        AppStrings.setupExercisePerformed('R U'),
      );
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(1, 1));
    });

    testWidgets('le mosse sbagliate dicono sbagliato e mostrano le giuste', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'U R');

      await tapKey(tester, _checkKey);

      final wrong = AppStrings.setupExerciseResult(ExerciseOutcome.wrong);
      expect(textOf(tester, _resultKey), wrong);
      expect(textOf(tester, setupExerciseExpectedLineKey(0)), 'R U');
      expect(
        textOf(tester, _performedKey),
        AppStrings.setupExercisePerformed('U R'),
      );
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 1));
    });

    testWidgets('dopo il controllo restano solo il risultato e Prossima', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'R U');

      await tapKey(tester, _checkKey);

      expect(find.byKey(_checkKey), findsNothing);
      expect(find.byKey(_retryKey), findsNothing);
      expect(find.byKey(_revealKey), findsNothing);
      expect(find.byKey(_nextKey), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseNext), findsOneWidget);
    });

    testWidgets('una wide scritta si esegue con le mosse del cubo', (
      tester,
    ) async {
      preference.replace(
        preference.current.replaced(_edgeL, SetupAlgorithm.parse(_wide)),
      );
      await showExercise(tester);
      await perform(tester, _wideOnCube);

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
    });

    testWidgets('mostrare le mosse conta come sbagliata', (tester) async {
      await showExercise(tester);

      await tapKey(tester, _revealKey);

      final shown = AppStrings.setupExerciseResult(ExerciseOutcome.revealed);
      expect(textOf(tester, _resultKey), shown);
      expect(textOf(tester, setupExerciseExpectedLineKey(0)), 'R U');
      expect(find.byKey(_performedKey), findsNothing);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 1));
    });

    testWidgets('dopo il controllo le mosse del cubo non cambiano niente', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'R U');
      await tapKey(tester, _checkKey);

      await perform(tester, 'F');

      expect(
        textOf(tester, _performedKey),
        AppStrings.setupExercisePerformed('R U'),
      );
    });

    testWidgets('Prossima domanda dà una domanda nuova senza mosse', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'R U');
      await tapKey(tester, _checkKey);

      await tapKey(tester, _nextKey);

      final label = AppStrings.setupExerciseLabel(_edgeL);
      expect(textOf(tester, _questionKey), isNot(label));
      expect(find.byKey(_resultKey), findsNothing);
      expect(find.byKey(_performedKey), findsNothing);
      expect(isOn(tester, _checkKey), isFalse);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(1, 1));
    });

    testWidgets('il punteggio somma le domande della sessione', (tester) async {
      await showExercise(tester);
      await perform(tester, 'R U');
      await tapKey(tester, _checkKey);
      await tapKey(tester, _nextKey);

      await tapKey(tester, _revealKey);
      await tapKey(tester, _nextKey);

      expect(textOf(tester, _scoreKey), 'Giuste: 1 su 2');
    });
  });

  group('SetupMovesExerciseScreen: alternative', () {
    testWidgets('la scorciatoia si chiede senza variante', (tester) async {
      await showExercise(tester, first: _shortcutA);

      final label = textOf(tester, _questionKey);
      expect(label, AppStrings.setupExerciseLabel(_shortcutA));
      expect(label.toLowerCase(), isNot(contains('variante')));
    });

    testWidgets('della scorciatoia vale la seconda variante', (tester) async {
      await showExercise(tester, first: _shortcutA);
      await perform(tester, defaultEdgeShortcuts['A']![1]);

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
    });

    testWidgets('della scorciatoia vale anche la prima variante', (
      tester,
    ) async {
      await showExercise(tester, first: _shortcutA);
      await performCube(tester, onCube(defaultEdgeShortcuts['A']![0]));

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
    });

    testWidgets('dopo la risposta si vedono tutte le alternative', (
      tester,
    ) async {
      await showExercise(tester, first: _shortcutA);

      await tapKey(tester, _revealKey);

      expect(textOf(tester, _expectedKey), AppStrings.setupExerciseHeading(2));
      expect(find.byKey(setupExerciseExpectedLineKey(0)), findsOneWidget);
      expect(find.byKey(setupExerciseExpectedLineKey(1)), findsOneWidget);
      expect(find.byKey(setupExerciseExpectedLineKey(2)), findsNothing);
    });

    testWidgets('la parità si chiede senza variante e vale ognuna', (
      tester,
    ) async {
      await showExercise(tester, first: _parity);
      final label = textOf(tester, _questionKey);
      expect(label, AppStrings.setupExerciseLabel(_parity));
      expect(label.toLowerCase(), isNot(contains('variante')));
      await performCube(tester, onCube(defaultParityAlgorithms.last));

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(textOf(tester, _expectedKey), AppStrings.setupExerciseHeading(3));
    });
  });

  group('SetupMovesExerciseScreen: nessuna voce', () {
    testWidgets('senza voci con mosse lo dice e non offre i comandi', (
      tester,
    ) async {
      final empty = SetupAlgorithm.parse('');
      preference.replace(
        SetupMovesData(
          edgeSetups: const {},
          cornerSetups: const {},
          edgeShortcuts: const {},
          edgeAlgorithm: empty,
          cornerAlgorithm: empty,
          parityAlgorithms: [empty],
        ),
      );

      await showExercise(tester);

      expect(find.byKey(_noneKey), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseNone), findsOneWidget);
      expect(find.byKey(_questionKey), findsNothing);
      expect(find.byKey(_checkKey), findsNothing);
      expect(find.byKey(_revealKey), findsNothing);
    });
  });

  group('SetupMovesExerciseScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showExercise(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le altre sezioni né la connessione', (tester) async {
      await showExercise(tester);

      for (final section in AppSections.all) {
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });

    testWidgets('non apre la trascrizione né la modifica', (tester) async {
      await showExercise(tester);

      expect(find.text(AppStrings.setupMovesWriteWithCube), findsNothing);
      expect(find.text(AppStrings.sectionTranscription), findsNothing);
      expect(find.text(AppStrings.setupMovesSave), findsNothing);
    });
  });
}
