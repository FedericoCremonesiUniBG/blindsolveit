import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/attempt_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// Le rotelle dell'orientamento.
const _pickerKey = ValueKey('attempt-orientation');

/// Il pulsante che apre la revisione della solve appena salvata.
const _reviewKey = ValueKey('attempt-review');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Una schermata da cui si apre quella del tentativo, per provare l'uscita.
class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AttemptScreen()),
          ),
          child: const Text('Apri'),
        ),
      ),
    );
  }
}

void main() {
  late FakeCubeConnection connection;
  late FakeUserDataRepository repository;
  late FakeScreenWakeLock wakeLock;
  late int nowMs;

  setUp(() {
    connection = FakeCubeConnection();
    repository = FakeUserDataRepository();
    wakeLock = FakeScreenWakeLock();
    nowMs = 0;
  });

  /// La schermata del tentativo (o [home]) con le dipendenze finte: il cubo,
  /// il database, il blocco dello schermo, uno scramble fisso e l'orologio.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const AttemptScreen(),
    bool databaseFails = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo: la prova guarda lo
        // stato di errore, senza timer in attesa.
        retry: (_, _) => null,
        overrides: [
          cubeConnectionProvider.overrideWithValue(connection),
          userDataRepositoryProvider.overrideWith((ref) {
            if (databaseFails) {
              throw StateError('database non disponibile');
            }
            return repository;
          }),
          screenWakeLockProvider.overrideWithValue(wakeLock),
          scrambleGeneratorProvider.overrideWithValue(
            () async => readMoves("R U' F2"),
          ),
          cubeClockProvider.overrideWithValue(() => nowMs),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(AttemptScreen)));

  /// Lascia arrivare gli eventi dei flussi e ridisegna la schermata.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// Connette il cubo finto e, se [known] non è null, ne rende noto lo stato.
  Future<void> connectCube(WidgetTester tester, [CubeState? known]) async {
    final manager = containerOf(tester).read(connectionManagerProvider);
    await tester.runAsync(() => manager.connect(_cube));
    if (known != null) {
      connection.setKnownState(known);
    }
    await refresh(tester);
  }

  /// Le mosse di [notation] eseguite sul cubo una dopo l'altra, a 100 ms
  /// l'una dall'altra a partire da [from].
  Future<void> userMoves(
    WidgetTester tester,
    String notation, {
    int from = 1000,
  }) async {
    var timestamp = from;
    for (final move in readMoves(notation)) {
      final current = connection.state;
      if (current is KnownCubeState) {
        connection.setKnownState(current.state.apply(move));
      }
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await refresh(tester);
    }
  }

  /// Sceglie [orientation] con le rotelle, come farebbe l'utente.
  Future<void> chooseOrientation(
    WidgetTester tester,
    Orientation orientation,
  ) async {
    final picker = tester.widget<OrientationWheels>(find.byKey(_pickerKey));
    picker.onChanged(orientation);
    await refresh(tester);
  }

  Future<void> tapStart(WidgetTester tester) async {
    await tester.tap(find.text(AppStrings.attemptStart));
    await refresh(tester);
  }

  /// Il passo [index] dello scramble, come lo mostra la schermata.
  Finder step(int index) => find.byKey(ValueKey('scramble-step-$index'));

  /// La correzione [index], come la mostra la schermata.
  Finder correction(int index) =>
      find.byKey(ValueKey('correction-step-$index'));

  Finder correctionText(int index, String notation) =>
      find.descendant(of: correction(index), matching: find.text(notation));

  Finder stepText(int index, String notation) =>
      find.descendant(of: step(index), matching: find.text(notation));

  TextDecoration? stepDecoration(WidgetTester tester, int index) {
    final text = tester.widget<Text>(
      find.descendant(of: step(index), matching: find.byType(Text)),
    );
    return text.style?.decoration;
  }

  group('AttemptScreen', () {
    testWidgets('a riposo propone un nuovo tentativo', (tester) async {
      await showScreen(tester);

      expect(find.text(AppStrings.attemptStart), findsOneWidget);
      expect(find.text(AppStrings.attemptIdleHint), findsOneWidget);
      expect(find.text(AppStrings.attemptCubeNotConnected), findsNothing);
    });

    testWidgets("a riposo propone l'orientamento standard", (tester) async {
      await showScreen(tester);

      expect(find.byKey(_pickerKey), findsOneWidget);
      expect(find.text(AppStrings.attemptOrientationLabel), findsOneWidget);
      expect(find.text(orientationLabel(Orientation.standard)), findsOneWidget);
    });

    testWidgets("l'orientamento scelto si vede e vale per il tentativo", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);

      await chooseOrientation(tester, _yellowTop());

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);

      await tapStart(tester);

      final orchestrator = containerOf(tester)
          .read(sessionOrchestratorProvider)
          .requireValue;
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });

    testWidgets('a riposo ci sono le due rotelle, non un elenco', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.byKey(orientationTopWheelKey), findsOneWidget);
      expect(find.byKey(orientationFrontWheelKey), findsOneWidget);
      expect(find.byType(DropdownButton<Orientation>), findsNothing);
    });

    testWidgets('girando le rotelle si sceglie e vale per il tentativo', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);

      await tester.drag(
        find.byKey(orientationTopWheelKey),
        const Offset(0, -orientationWheelItemExtent),
      );
      await tester.pumpAndSettle();

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);

      await tapStart(tester);

      final orchestrator = containerOf(tester)
          .read(sessionOrchestratorProvider)
          .requireValue;
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });

    testWidgets("durante il tentativo l'orientamento non si sceglie", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);

      await tapStart(tester);

      expect(find.byKey(_pickerKey), findsNothing);
    });

    testWidgets('senza il cubo connesso il tocco avvisa', (tester) async {
      await showScreen(tester);

      await tapStart(tester);

      expect(find.text(AppStrings.attemptCubeNotConnected), findsOneWidget);
      expect(find.text(AppStrings.attemptStart), findsOneWidget);
    });

    testWidgets('se il database non si apre la schermata lo dice', (
      tester,
    ) async {
      await showScreen(tester, databaseFails: true);

      expect(find.text(AppStrings.attemptUnavailable), findsOneWidget);
      expect(find.text(AppStrings.attemptStart), findsNothing);
    });

    testWidgets(
      'a stato sconosciuto chiede di risolvere e poi dà lo scramble',
      (tester) async {
        await showScreen(tester);
        await connectCube(tester);

        await tapStart(tester);

        expect(find.text(AppStrings.attemptConfirmSolved), findsOneWidget);

        await tester.tap(find.text(AppStrings.connectionSolved));
        await refresh(tester);

        expect(find.text(AppStrings.attemptScrambleHint), findsOneWidget);
        expect(stepText(0, 'R'), findsOneWidget);
        expect(stepText(1, "U'"), findsOneWidget);
        expect(stepText(2, 'F2'), findsOneWidget);
      },
    );

    testWidgets("lo scramble compare e le mosse fanno avanzare l'indicatore", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);

      await tapStart(tester);

      expect(stepText(0, 'R'), findsOneWidget);
      expect(stepDecoration(tester, 0), isNot(TextDecoration.lineThrough));

      await userMoves(tester, 'R');

      expect(stepDecoration(tester, 0), TextDecoration.lineThrough);
      expect(stepDecoration(tester, 1), isNot(TextDecoration.lineThrough));
    });

    testWidgets('una mossa sbagliata mostra le correzioni', (tester) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      expect(correction(0), findsNothing);

      await userMoves(tester, 'F L');

      expect(find.text(AppStrings.attemptCorrectionHint), findsOneWidget);
      expect(find.text(AppStrings.attemptScrambleHint), findsNothing);
      expect(correctionText(0, "L'"), findsOneWidget);
      expect(correctionText(1, "F'"), findsOneWidget);
      expect(step(0), findsNothing);
    });

    testWidgets('eseguite le correzioni lo scramble riappare', (tester) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      await userMoves(tester, 'R');

      await userMoves(tester, 'F', from: 2000);
      expect(step(0), findsNothing);

      await userMoves(tester, "F'", from: 3000);

      expect(find.text(AppStrings.attemptCorrectionHint), findsNothing);
      expect(find.text(AppStrings.attemptScrambleHint), findsOneWidget);
      expect(correction(0), findsNothing);
      expect(stepDecoration(tester, 0), TextDecoration.lineThrough);
      expect(stepDecoration(tester, 1), isNot(TextDecoration.lineThrough));
    });

    testWidgets('se le correzioni non bastano chiede di risolvere il cubo', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      await userMoves(tester, 'F');

      // Lo stato noto del cubo non è quello del punto raggiunto.
      connection.setKnownState(CubeState.solved.apply(readMoves('R').single));
      connection.emitMove(TimedMove(readMoves("F'").single, 1100));
      await refresh(tester);

      expect(find.text(AppStrings.attemptMistake), findsOneWidget);
      expect(find.text(AppStrings.attemptCorrectionHint), findsNothing);
      expect(step(0), findsNothing);
    });

    testWidgets('in memo il cronometro corre e un tocco chiude il tentativo', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);

      await userMoves(tester, "R U' F F");

      expect(find.text(AppStrings.attemptMemo), findsOneWidget);
      expect(find.text(AppStrings.attemptFinishHint), findsOneWidget);

      // La memo parte all'istante 1300 dell'ultima mossa dello scramble.
      nowMs = 2300;
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1.0'), findsOneWidget);

      nowMs = 5000;
      await tester.tap(find.text(AppStrings.attemptFinishHint));
      await refresh(tester);
      expect(find.text(AppStrings.attemptEnding), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await refresh(tester);

      // Nessuna mossa dopo lo scramble: il cubo non è risolto.
      expect(find.text(AppStrings.attemptResultDnf), findsOneWidget);
      expect(find.text(AppStrings.attemptSaved), findsOneWidget);
      expect(find.text(AppStrings.attemptStart), findsOneWidget);
      expect(repository.saved, hasLength(1));
    });

    testWidgets('in memo un tocco sul cubo chiude il tentativo', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      await userMoves(tester, "R U' F F");
      final cube = find.byType(Cube3DRendererView);
      await tester.ensureVisible(cube);
      await tester.pump();

      nowMs = 5000;
      await tester.tapAt(tester.getCenter(cube));
      await refresh(tester);

      expect(find.text(AppStrings.attemptEnding), findsOneWidget);
    });

    testWidgets("a tentativo finito l'orientamento si sceglie ancora", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      await userMoves(tester, "R U' F F");
      nowMs = 5000;
      await tester.tap(find.text(AppStrings.attemptFinishHint));
      await refresh(tester);
      await tester.pump(const Duration(seconds: 2));
      await refresh(tester);
      expect(find.text(AppStrings.attemptResultDnf), findsOneWidget);

      await chooseOrientation(tester, _yellowTop());

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
    });

    testWidgets("l'app in secondo piano interrompe il tentativo", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await refresh(tester);

      expect(
        find.text(AppStrings.attemptInterruptedInBackground),
        findsOneWidget,
      );
      expect(find.text(AppStrings.attemptStart), findsOneWidget);
      expect(wakeLock.isOn, isFalse);
    });

    testWidgets('uscire dalla schermata interrompe il tentativo', (
      tester,
    ) async {
      await showScreen(tester, home: const _Opener());
      await tester.tap(find.text('Apri'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await refresh(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      final orchestrator = containerOf(tester)
          .read(sessionOrchestratorProvider)
          .requireValue;
      final reasons = collect(orchestrator.interruptions);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(reasons, [InterruptionReason.leftScreen]);
      expect(wakeLock.isOn, isFalse);
      expect(repository.saved, isEmpty);
    });
  });

  group('AttemptScreen: rivedere la solve', () {
    /// Un tentativo chiuso senza mosse dopo lo scramble: finisce in DNF e,
    /// se il deposito risponde, viene salvato con l'id 1.
    Future<void> finishAttempt(WidgetTester tester) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      await tapStart(tester);
      await userMoves(tester, "R U' F F");
      nowMs = 5000;
      await tester.tap(find.text(AppStrings.attemptFinishHint));
      await refresh(tester);
      await tester.pump(const Duration(seconds: 2));
      await refresh(tester);
    }

    testWidgets('a tentativo salvato il risultato offre di rivedere la solve', (
      tester,
    ) async {
      await finishAttempt(tester);

      expect(find.text(AppStrings.attemptSaved), findsOneWidget);
      expect(find.byKey(_reviewKey), findsOneWidget);
      expect(find.text(AppStrings.attemptReview), findsOneWidget);
    });

    testWidgets("a riposo e durante il tentativo il pulsante non c'è", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester, CubeState.solved);
      expect(find.byKey(_reviewKey), findsNothing);

      await tapStart(tester);
      expect(find.byKey(_reviewKey), findsNothing);

      await userMoves(tester, "R U' F F");
      expect(find.text(AppStrings.attemptMemo), findsOneWidget);
      expect(find.byKey(_reviewKey), findsNothing);
    });

    testWidgets("se il salvataggio fallisce il pulsante non c'è", (
      tester,
    ) async {
      repository.saveFailure = StateError('database non scrivibile');

      await finishAttempt(tester);

      expect(find.text(AppStrings.attemptNotSaved), findsOneWidget);
      expect(find.byKey(_reviewKey), findsNothing);
    });

    testWidgets('il pulsante apre la revisione della solve salvata', (
      tester,
    ) async {
      await finishAttempt(tester);
      expect(find.byType(SolveReviewScreen), findsNothing);

      await tester.ensureVisible(find.byKey(_reviewKey));
      await tester.tap(find.byKey(_reviewKey));
      await tester.pumpAndSettle();

      final screen = tester.widget<SolveReviewScreen>(
        find.byType(SolveReviewScreen),
      );
      expect(screen.attemptId, 1);
      expect(find.text(AppStrings.reviewTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('review-outcome')), findsOneWidget);
    });

    testWidgets('chiusa la revisione il risultato è ancora lì', (tester) async {
      await finishAttempt(tester);
      await tester.ensureVisible(find.byKey(_reviewKey));
      await tester.tap(find.byKey(_reviewKey));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SolveReviewScreen), findsNothing);
      expect(find.text(AppStrings.attemptResultDnf), findsOneWidget);
      expect(find.text(AppStrings.attemptSaved), findsOneWidget);
      expect(find.byKey(_reviewKey), findsOneWidget);
      expect(repository.saved, hasLength(1));
    });

    testWidgets('aprire la revisione non interrompe né fa ricominciare', (
      tester,
    ) async {
      await finishAttempt(tester);
      final orchestrator = containerOf(tester)
          .read(sessionOrchestratorProvider)
          .requireValue;
      final reasons = collect(orchestrator.interruptions);

      await tester.ensureVisible(find.byKey(_reviewKey));
      await tester.tap(find.byKey(_reviewKey));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(reasons, isEmpty);
      expect(find.text(AppStrings.attemptStart), findsOneWidget);
      expect(repository.saved, hasLength(1));
    });
  });
}
