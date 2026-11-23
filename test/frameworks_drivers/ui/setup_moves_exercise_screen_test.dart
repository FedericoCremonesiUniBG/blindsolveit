import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/setup_moves_data_of.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeA = SetupMovesEntry.edgeSetup('A');
const _edgeL = SetupMovesEntry.edgeSetup('L');
const _cornerG = SetupMovesEntry.cornerSetup('G');
const _edgeAlgorithm = SetupMovesEntry.edgeAlgorithm();
const _parity = SetupMovesEntry.parityAlgorithm(0);

const _scoreKey = ValueKey('setup-exercise-score');
const _questionKey = ValueKey('setup-exercise-question');
const _noticeKey = ValueKey('setup-exercise-cube-notice');
const _holdKey = ValueKey('setup-exercise-hold');
const _promptKey = ValueKey('setup-exercise-prompt');
const _countKey = ValueKey('setup-exercise-count');
const _performedKey = ValueKey('setup-exercise-performed');
const _checkKey = ValueKey('setup-exercise-check');
const _retryKey = ValueKey('setup-exercise-retry');
const _revealKey = ValueKey('setup-exercise-reveal');
const _resultKey = ValueKey('setup-exercise-result');
const _performedHeadingKey = ValueKey('setup-exercise-performed-heading');
const _noPerformedKey = ValueKey('setup-exercise-no-performed');
const _savedHeadingKey = ValueKey('setup-exercise-saved-heading');
const _conventionKey = ValueKey('setup-exercise-convention');
const _nextKey = ValueKey('setup-exercise-next');
const _noneKey = ValueKey('setup-exercise-none');

/// Le righe del resoconto dello scambio della lettera L e della lettera A
/// degli spigoli e della lettera G degli angoli: setup, algoritmo e undo.
const _swapL = ['Setup: R U', 'Algoritmo: F', "Undo setup: U' R'"];
const _swapA = ['Setup: U', 'Algoritmo: F', "Undo setup: U'"];
const _swapG = ['Setup: U', 'Algoritmo: R', "Undo setup: U'"];

/// Una sequenza scritta con una wide, e ciò che il cubo comunica eseguendola.
const _wide = "Uw R U R' U' Uw'";
const _wideOnCube = "D B U B' U' D'";

/// Dei dati con poche mosse facili da eseguire. Lo scambio della lettera L
/// degli spigoli è `R U`, `F` e `U' R'`; quello della lettera A è `U`, `F` e
/// `U'`, oppure `B D` o `D B`; quello della lettera G degli angoli è `U`, `R`
/// e `U'`. I soli algoritmi sono `F`, `R` e la parità `D` o `B`.
SetupMovesPreference _preference() {
  final preference = SetupMovesPreference();
  preference.replace(
    setupMovesDataOf(
      edgeSetups: {'A': 'U', 'L': 'R U'},
      edgeShortcuts: {
        'A': ['B D', 'D B'],
      },
      edgeAlgorithm: 'F',
      cornerSetups: {'G': 'U'},
      cornerAlgorithm: 'R',
      parity: ['D', 'B'],
    ),
  );
  return preference;
}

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
    preference = _preference();
  });

  Future<void> connectCube(WidgetTester tester) async {
    await tester.runAsync(() => manager.connect(_cube));
    await tester.pumpAndSettle();
  }

  /// L'esercizio dell'[category] che chiede per prima la voce [first] e poi, a
  /// ogni domanda, la prima voce possibile diversa dalla precedente. Con
  /// [connected] il cubo finto è già connesso. Con [theme] la schermata usa
  /// quel tema, senza il tema di prova di Material.
  Future<void> showExercise(
    WidgetTester tester, {
    SetupMovesEntry first = _edgeL,
    ExerciseCategory category = ExerciseCategory.edges,
    Orientation orientation = Orientation.standard,
    bool connected = true,
    ThemeData? theme,
  }) async {
    var calls = 0;
    exercise = SetupMovesExercise(
      manager,
      () => preference.current,
      category: category,
      initialOrientation: orientation,
      nextInt: (max) {
        calls++;
        if (calls > 1) {
          return 0;
        }
        final questions = ExerciseQuestion.of(preference.current, category);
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
          setupMovesExercisePresenterProvider(category)
              .overrideWithValue(presenter),
        ],
        child: MaterialApp(
          theme: theme,
          home: SetupMovesExerciseScreen(category: category),
        ),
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

  /// Il testo di un widget trovato con la chiave [key].
  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  /// Vero se il pulsante con la chiave [key] è acceso.
  bool isOn(WidgetTester tester, Key key) =>
      tester.widget<ButtonStyleButton>(find.byKey(key)).onPressed != null;

  /// I colori del tema della schermata.
  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold))).colorScheme;

  /// Il verde del tema della schermata.
  SuccessColors successOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold))).successColors;

  /// Il riquadro del verdetto.
  Card verdictCard(WidgetTester tester) => tester.widget<Card>(
    find.ancestor(of: find.byKey(_resultKey), matching: find.byType(Card)),
  );

  /// Il testo delle righe del resoconto con le chiavi date da [keyOf], finché
  /// ce ne sono.
  List<String> linesOf(
    WidgetTester tester,
    ValueKey<String> Function(int index) keyOf,
  ) {
    final lines = <String>[];
    while (find.byKey(keyOf(lines.length)).evaluate().isNotEmpty) {
      lines.add(textOf(tester, keyOf(lines.length)));
    }
    return lines;
  }

  List<String> performedLines(WidgetTester tester) =>
      linesOf(tester, setupExercisePerformedLineKey);

  /// Le righe del modo accettato numero [group] da 0 nelle mosse salvate.
  List<String> savedLines(WidgetTester tester, int group) =>
      linesOf(tester, (index) => setupExerciseSavedLineKey(group, index));

  /// Una risposta giusta data con le mosse del cubo di una sequenza salvata
  /// con una wide: il resoconto ha la nota sulla convenzione.
  Future<void> answerWithConvention(WidgetTester tester) async {
    preference.replace(
      preference.current.replaced(
        const SetupMovesEntry.edgeShortcut('A', 0),
        SetupAlgorithm.parse(_wide),
      ),
    );
    await showExercise(tester, first: _edgeA);
    await perform(tester, _wideOnCube);
    await tapKey(tester, _checkKey);
  }

  group('SetupMovesExerciseScreen: domanda', () {
    testWidgets('mostra il titolo, la domanda e il punteggio', (tester) async {
      await showExercise(tester);

      final title = AppStrings.setupExerciseScreenTitle(ExerciseCategory.edges);
      expect(find.text(title), findsOneWidget);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 0));
      expect(
        textOf(tester, _promptKey),
        AppStrings.setupExercisePrompt(ExerciseCategory.edges),
      );
      expect(
        textOf(tester, _questionKey),
        AppStrings.setupExerciseLabel(_edgeL),
      );
    });

    testWidgets('il punteggio sta in fondo, sotto i comandi', (tester) async {
      await showExercise(tester);

      final score = tester.getTopLeft(find.byKey(_scoreKey)).dy;
      expect(score, greaterThan(tester.getTopLeft(find.byKey(_revealKey)).dy));
      expect(score, greaterThan(tester.getTopLeft(find.byKey(_checkKey)).dy));
      expect(
        score,
        greaterThan(tester.getTopLeft(find.byKey(_questionKey)).dy),
      );
    });

    testWidgets('per i soli algoritmi chiede un algoritmo', (tester) async {
      await showExercise(
        tester,
        first: _edgeAlgorithm,
        category: ExerciseCategory.algorithms,
      );

      final algorithms = ExerciseCategory.algorithms;
      expect(
        find.text(AppStrings.setupExerciseScreenTitle(algorithms)),
        findsOneWidget,
      );
      expect(
        textOf(tester, _promptKey),
        AppStrings.setupExercisePrompt(algorithms),
      );
      expect(
        textOf(tester, _questionKey),
        AppStrings.setupExerciseLabel(_edgeAlgorithm),
      );
    });

    testWidgets('per gli angoli chiede una lettera degli angoli', (
      tester,
    ) async {
      await showExercise(
        tester,
        first: _cornerG,
        category: ExerciseCategory.corners,
      );

      expect(
        textOf(tester, _questionKey),
        AppStrings.setupExerciseLabel(_cornerG),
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
      expect(find.byKey(_performedHeadingKey), findsNothing);
      expect(find.byKey(_savedHeadingKey), findsNothing);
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

    testWidgets('Cancellare le mosse le toglie e riaspetta', (tester) async {
      await showExercise(tester);
      await perform(tester, 'R U');

      await tapKey(tester, _retryKey);

      expect(find.byKey(_performedKey), findsNothing);
      expect(find.text(AppStrings.setupExerciseWaiting), findsOneWidget);
      expect(isOn(tester, _checkKey), isFalse);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 0));
    });

    testWidgets('i pulsanti per rifare e per rinunciare dicono cosa fanno', (
      tester,
    ) async {
      await showExercise(tester);

      expect(
        find.descendant(
          of: find.byKey(_retryKey),
          matching: find.text(AppStrings.setupExerciseRetry),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(_revealKey),
          matching: find.text(AppStrings.setupExerciseReveal),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Controllare, Cancellare e Rinunciare pesano sempre meno', (
      tester,
    ) async {
      await showExercise(tester);

      expect(tester.widget(find.byKey(_checkKey)), isA<FilledButton>());
      expect(tester.widget(find.byKey(_retryKey)), isA<OutlinedButton>());
      expect(tester.widget(find.byKey(_revealKey)), isA<TextButton>());
    });
  });

  group('SetupMovesExerciseScreen: disposizione', () {
    testWidgets('la domanda sta in alto e i comandi in fondo', (tester) async {
      await showExercise(tester);

      final label = tester.getTopLeft(find.byKey(_questionKey)).dy;
      final check = tester.getTopLeft(find.byKey(_checkKey)).dy;
      final retry = tester.getTopLeft(find.byKey(_retryKey)).dy;
      final reveal = tester.getTopLeft(find.byKey(_revealKey)).dy;
      final score = tester.getBottomLeft(find.byKey(_scoreKey)).dy;
      expect(label, lessThan(400));
      expect(check, greaterThan(3000));
      expect(retry, greaterThan(check));
      expect(reveal, greaterThan(retry));
      expect(score, greaterThan(3900));
    });

    testWidgets('dopo la risposta Prossima domanda sta in fondo', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final next = tester.getTopLeft(find.byKey(_nextKey)).dy;
      final report = tester.getTopLeft(find.byKey(_performedHeadingKey)).dy;
      expect(next, greaterThan(report));
      expect(next, greaterThan(3500));
      expect(tester.getBottomLeft(find.byKey(_scoreKey)).dy, greaterThan(3900));
    });

    testWidgets('dopo la risposta restano il nome della voce e non la presa', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      expect(find.byKey(_questionKey), findsOneWidget);
      expect(
        textOf(tester, _questionKey),
        AppStrings.setupExerciseLabel(_edgeL),
      );
      expect(find.byKey(_holdKey), findsNothing);
      expect(find.byKey(_promptKey), findsNothing);
    });

    testWidgets('i pulsanti principali sono larghi quanto il contenuto', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      final check = tester.getSize(find.byKey(_checkKey));
      expect(check.width, 400 - 2 * AppSpacing.medium);
      expect(check.height, greaterThanOrEqualTo(64));

      await tapKey(tester, _checkKey);

      final next = tester.getSize(find.byKey(_nextKey));
      expect(next.width, 400 - 2 * AppSpacing.medium);
      expect(next.height, greaterThanOrEqualTo(64));
    });

    testWidgets('su uno schermo basso la schermata scorre senza sforare', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");
      await tester.binding.setSurfaceSize(const Size(400, 300));

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(_checkKey), findsOneWidget);
      expect(find.byKey(_scoreKey), findsOneWidget);
    });
  });

  group('SetupMovesExerciseScreen: verdetto e resoconto', () {
    testWidgets('lo scambio giusto dice giusto e divide le mosse', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(
        textOf(tester, _performedHeadingKey),
        AppStrings.setupExercisePerformedHeading,
      );
      expect(performedLines(tester), _swapL);
      expect(
        textOf(tester, _savedHeadingKey),
        AppStrings.setupExerciseSavedHeading(1),
      );
      expect(savedLines(tester, 0), _swapL);
      expect(savedLines(tester, 1), isEmpty);
      expect(find.byKey(_conventionKey), findsNothing);
    });

    testWidgets('il verdetto giusto è in evidenza, verde e con la spunta', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      expect(verdictCard(tester).color, successOf(tester).container);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsNothing);
    });

    testWidgets('il testo e la spunta del verdetto giusto sono verdi', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final success = successOf(tester);
      final text = tester.widget<Text>(find.byKey(_resultKey));
      final icon = tester.widget<Icon>(find.byIcon(Icons.check_circle));
      expect(text.style?.color, success.onContainer);
      expect(icon.color, success.onContainer);
    });

    testWidgets('il verdetto giusto segue il tema scuro', (tester) async {
      await showExercise(tester, theme: AppTheme.dark());
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final dark = AppTheme.dark().successColors;
      expect(verdictCard(tester).color, dark.container);
      expect(dark.container, isNot(AppTheme.light().successColors.container));
    });

    testWidgets('lo scambio sbagliato dice sbagliato e non divide', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'U R');

      await tapKey(tester, _checkKey);

      final wrong = AppStrings.setupExerciseResult(ExerciseOutcome.wrong);
      expect(textOf(tester, _resultKey), wrong);
      expect(performedLines(tester), ['U R']);
      expect(savedLines(tester, 0), _swapL);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 1));
    });

    testWidgets('il verdetto sbagliato è in evidenza, con la croce', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'U R');

      await tapKey(tester, _checkKey);

      final colors = colorsOf(tester);
      expect(verdictCard(tester).color, colors.errorContainer);
      expect(verdictCard(tester).color, isNot(successOf(tester).container));
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('le mosse mostrate non hanno il verde del giusto', (
      tester,
    ) async {
      await showExercise(tester);

      await tapKey(tester, _revealKey);

      expect(verdictCard(tester).color, colorsOf(tester).errorContainer);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
    });

    testWidgets('il verdetto compare sopra il resoconto', (tester) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final verdict = tester.getTopLeft(find.byKey(_resultKey)).dy;
      final report = tester.getTopLeft(find.byKey(_performedHeadingKey)).dy;
      expect(verdict, lessThan(report));
    });

    testWidgets('il punteggio resta in fondo anche dopo la risposta', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      final score = tester.getTopLeft(find.byKey(_scoreKey)).dy;
      expect(score, greaterThan(tester.getTopLeft(find.byKey(_nextKey)).dy));
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(1, 1));
    });

    testWidgets('dopo il controllo restano solo il resoconto e Prossima', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      expect(find.byKey(_checkKey), findsNothing);
      expect(find.byKey(_retryKey), findsNothing);
      expect(find.byKey(_revealKey), findsNothing);
      expect(find.byKey(_performedKey), findsNothing);
      expect(find.byKey(_nextKey), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseNext), findsOneWidget);
    });

    testWidgets('le mosse wide si salvano diverse da quelle del cubo', (
      tester,
    ) async {
      preference.replace(
        preference.current.replaced(
          const SetupMovesEntry.edgeShortcut('A', 0),
          SetupAlgorithm.parse(_wide),
        ),
      );
      await showExercise(tester, first: _edgeA);
      await perform(tester, _wideOnCube);

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(performedLines(tester), ['Algoritmo: $_wideOnCube']);
      expect(savedLines(tester, 0), ['Algoritmo: $_wide']);
      expect(find.byKey(_conventionKey), findsOneWidget);
      expect(
        textOf(tester, _conventionKey),
        AppStrings.setupExerciseConvention,
      );
    });

    testWidgets('la nota sulla convenzione è più piccola del resoconto', (
      tester,
    ) async {
      await answerWithConvention(tester);

      final theme = Theme.of(tester.element(find.byKey(_conventionKey)));
      final note = tester.widget<Text>(find.byKey(_conventionKey));
      final line = tester.element(find.byKey(setupExerciseSavedLineKey(0, 0)));
      final lineSize = DefaultTextStyle.of(line).style.fontSize;
      expect(note.style?.fontSize, theme.textTheme.bodySmall?.fontSize);
      expect(note.style!.fontSize!, lessThan(lineSize!));
    });

    testWidgets('la nota sulla convenzione ha il colore più chiaro', (
      tester,
    ) async {
      await answerWithConvention(tester);

      final colors = colorsOf(tester);
      final note = tester.widget<Text>(find.byKey(_conventionKey));
      expect(note.style?.color, colors.onSurfaceVariant);
      expect(note.style?.color, isNot(colors.onSurface));
    });

    testWidgets("senza wide la nota sulla convenzione non c'è", (tester) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");

      await tapKey(tester, _checkKey);

      expect(find.byKey(_conventionKey), findsNothing);
    });

    testWidgets('una risposta sbagliata non ha la nota sulla convenzione', (
      tester,
    ) async {
      preference.replace(
        preference.current.replaced(
          const SetupMovesEntry.edgeShortcut('A', 0),
          SetupAlgorithm.parse(_wide),
        ),
      );
      await showExercise(tester, first: _edgeA);
      await perform(tester, 'R U');

      await tapKey(tester, _checkKey);

      expect(find.byKey(_conventionKey), findsNothing);
    });

    testWidgets('rinunciare mostra la soluzione e conta come sbagliata', (
      tester,
    ) async {
      await showExercise(tester);

      await tapKey(tester, _revealKey);

      final shown = AppStrings.setupExerciseResult(ExerciseOutcome.revealed);
      expect(textOf(tester, _resultKey), shown);
      expect(find.byKey(_noPerformedKey), findsOneWidget);
      expect(
        textOf(tester, _noPerformedKey),
        AppStrings.setupExerciseNoMovesPerformed,
      );
      expect(performedLines(tester), isEmpty);
      expect(savedLines(tester, 0), _swapL);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 1));
    });

    testWidgets('rinunciare dopo alcune mosse riporta quelle eseguite', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, 'R U');

      await tapKey(tester, _revealKey);

      expect(performedLines(tester), ['R U']);
      expect(find.byKey(_noPerformedKey), findsNothing);
    });

    testWidgets('dopo il controllo le mosse del cubo non cambiano niente', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");
      await tapKey(tester, _checkKey);

      await perform(tester, 'F');

      expect(performedLines(tester), _swapL);
    });

    testWidgets('Prossima domanda dà una domanda nuova senza resoconto', (
      tester,
    ) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");
      await tapKey(tester, _checkKey);

      await tapKey(tester, _nextKey);

      final label = AppStrings.setupExerciseLabel(_edgeL);
      expect(textOf(tester, _questionKey), isNot(label));
      expect(find.byKey(_resultKey), findsNothing);
      expect(find.byKey(_performedHeadingKey), findsNothing);
      expect(find.byKey(_performedKey), findsNothing);
      expect(isOn(tester, _checkKey), isFalse);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(1, 1));
    });

    testWidgets('il punteggio somma le domande', (tester) async {
      await showExercise(tester);
      await perform(tester, "R U F U' R'");
      await tapKey(tester, _checkKey);
      await tapKey(tester, _nextKey);

      await tapKey(tester, _revealKey);
      await tapKey(tester, _nextKey);

      expect(textOf(tester, _scoreKey), 'Giuste: 1 su 2');
    });
  });

  group('SetupMovesExerciseScreen: alternative', () {
    testWidgets('una lettera con scorciatoie si chiede senza variante', (
      tester,
    ) async {
      await showExercise(tester, first: _edgeA);

      final label = textOf(tester, _questionKey);
      expect(label, AppStrings.setupExerciseLabel(_edgeA));
      expect(label.toLowerCase(), isNot(contains('variante')));
    });

    testWidgets('della lettera A vale la sequenza con setup', (tester) async {
      await showExercise(tester, first: _edgeA);
      await perform(tester, "U F U'");

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(savedLines(tester, 0), _swapA);
      expect(savedLines(tester, 1), isEmpty);
    });

    testWidgets('della lettera A vale la seconda scorciatoia', (tester) async {
      await showExercise(tester, first: _edgeA);
      await perform(tester, 'D B');

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(performedLines(tester), ['Algoritmo: D B']);
      expect(savedLines(tester, 0), ['Algoritmo: D B']);
      expect(savedLines(tester, 1), isEmpty);
      expect(
        textOf(tester, _savedHeadingKey),
        AppStrings.setupExerciseSavedHeading(1),
      );
    });

    testWidgets('dopo un errore si vedono tutti i modi accettati', (
      tester,
    ) async {
      await showExercise(tester, first: _edgeA);

      await tapKey(tester, _revealKey);

      expect(
        textOf(tester, _savedHeadingKey),
        AppStrings.setupExerciseSavedHeading(3),
      );
      expect(savedLines(tester, 0), _swapA);
      expect(savedLines(tester, 1), ['Algoritmo: B D']);
      expect(savedLines(tester, 2), ['Algoritmo: D B']);
      expect(savedLines(tester, 3), isEmpty);
    });

    testWidgets('la parità si chiede senza variante e vale ognuna', (
      tester,
    ) async {
      await showExercise(
        tester,
        first: _parity,
        category: ExerciseCategory.algorithms,
      );
      final label = textOf(tester, _questionKey);
      expect(label, AppStrings.setupExerciseLabel(_parity));
      expect(label.toLowerCase(), isNot(contains('variante')));
      await perform(tester, 'B');

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(performedLines(tester), ['Algoritmo: B']);
      expect(savedLines(tester, 0), ['Algoritmo: B']);
    });

    testWidgets("l'angolo G si esegue con setup, algoritmo e annullamento", (
      tester,
    ) async {
      await showExercise(
        tester,
        first: _cornerG,
        category: ExerciseCategory.corners,
      );
      await perform(tester, "U R U'");

      await tapKey(tester, _checkKey);

      final right = AppStrings.setupExerciseResult(ExerciseOutcome.correct);
      expect(textOf(tester, _resultKey), right);
      expect(performedLines(tester), _swapG);
    });
  });

  group('SetupMovesExerciseScreen: nessuna voce', () {
    testWidgets('senza voci con mosse lo dice e non offre i comandi', (
      tester,
    ) async {
      preference.replace(setupMovesDataOf());

      await showExercise(tester);

      expect(find.byKey(_noneKey), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseNone), findsOneWidget);
      expect(find.byKey(_questionKey), findsNothing);
      expect(find.byKey(_checkKey), findsNothing);
      expect(find.byKey(_revealKey), findsNothing);
      expect(textOf(tester, _scoreKey), AppStrings.setupExerciseScore(0, 0));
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
