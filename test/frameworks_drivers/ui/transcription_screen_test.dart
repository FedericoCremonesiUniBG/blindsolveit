import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';
import 'package:blindsolveit/frameworks_drivers/ui/transcription_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';

import '../../fixtures/fake_clipboard.dart';
import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _pickerKey = ValueKey('transcription-orientation');
const _startKey = ValueKey('transcription-start');
const _finishKey = ValueKey('transcription-finish');
const _textKey = ValueKey('transcription-text');
const _copyKey = ValueKey('transcription-copy');
const _rewriteKey = ValueKey('transcription-rewrite');
const _newKey = ValueKey('transcription-new');

/// Il testo che la tastiera della notazione mostra, e il suo tasto per
/// cancellare tutto.
const _keyboardTextKey = ValueKey('notation-text');
const _keyboardClearKey = ValueKey('notation-clear');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
/// U e D si scambiano, R e L si scambiano, F e B restano.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// I tasti che scrivono `Uw R U R' U' Uw'`.
const _wideSexyKeys = [
  NotationKey.up,
  NotationKey.wide,
  NotationKey.right,
  NotationKey.up,
  NotationKey.right,
  NotationKey.prime,
  NotationKey.up,
  NotationKey.prime,
  NotationKey.up,
  NotationKey.wide,
  NotationKey.prime,
];

/// Una schermata da cui si apre quella della trascrizione, per provare
/// l'uscita.
class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const TranscriptionScreen(),
            ),
          ),
          child: const Text('Apri'),
        ),
      ),
    );
  }
}

void main() {
  late FakeCubeConnection connection;
  late FakeClipboard clipboard;
  late OrientationPreference preference;

  setUp(() {
    connection = FakeCubeConnection();
    clipboard = FakeClipboard();
    preference = OrientationPreference();
  });

  /// La schermata della trascrizione (o [home]) con il cubo finto e gli
  /// appunti finti, su uno schermo largo [width] e molto alto perché ci
  /// stia tutto.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const TranscriptionScreen(),
    double width = 400,
  }) async {
    clipboard.install(tester);
    await tester.binding.setSurfaceSize(Size(width, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cubeConnectionProvider.overrideWithValue(connection),
          orientationPreferenceProvider.overrideWithValue(preference),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pump();
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  /// Lascia arrivare gli eventi dei flussi e ridisegna la schermata.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// Connette il cubo finto.
  Future<void> connectCube(WidgetTester tester) async {
    final manager = containerOf(tester).read(connectionManagerProvider);
    await tester.runAsync(() => manager.connect(_cube));
    await refresh(tester);
  }

  /// Le mosse di [notation] eseguite sul cubo, una dopo l'altra, a quarti di
  /// giro come le comunica il cubo.
  Future<void> userMoves(
    WidgetTester tester,
    String notation, {
    int from = 1000,
  }) async {
    var timestamp = from;
    for (final move in quarterTurns(readMoves(notation))) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await refresh(tester);
    }
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await refresh(tester);
  }

  /// Scrive con la tastiera della notazione, un tasto dopo l'altro.
  Future<void> type(WidgetTester tester, List<NotationKey> keys) async {
    for (final key in keys) {
      await tap(tester, ValueKey('notation-key-${key.name}'));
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

  /// Il testo della trascrizione, come lo mostra la schermata.
  String transcript(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_textKey)).data!;

  /// Il testo che la tastiera mostra.
  String keyboard(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_keyboardTextKey)).data!;

  /// Connette il cubo, avvia la trascrizione, esegue [notation] e la finisce.
  Future<void> record(WidgetTester tester, String notation) async {
    await connectCube(tester);
    await tap(tester, _startKey);
    await userMoves(tester, notation);
    await tap(tester, _finishKey);
  }

  group('TranscriptionScreen: a riposo', () {
    testWidgets('mostra il titolo, il suggerimento e il pulsante', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.sectionTranscription), findsOneWidget);
      expect(find.text(AppStrings.transcriptionIdleHint), findsOneWidget);
      expect(find.byKey(_startKey), findsOneWidget);
      expect(find.text(AppStrings.transcriptionStart), findsOneWidget);
      expect(find.text(AppStrings.transcriptionCubeNotConnected), findsNothing);
    });

    testWidgets("propone l'orientamento standard", (tester) async {
      await showScreen(tester);

      expect(find.byKey(_pickerKey), findsOneWidget);
      expect(
        find.text(AppStrings.transcriptionOrientationLabel),
        findsOneWidget,
      );
      expect(find.text(orientationLabel(Orientation.standard)), findsOneWidget);
    });

    testWidgets("parte dall'orientamento scelto nelle preferenze", (
      tester,
    ) async {
      preference.choose(_yellowTop());

      await showScreen(tester);

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
    });

    testWidgets('a riposo ci sono le due rotelle, non un elenco', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.byKey(orientationTopWheelKey), findsOneWidget);
      expect(find.byKey(orientationFrontWheelKey), findsOneWidget);
      expect(find.byType(DropdownButton<Orientation>), findsNothing);
    });

    testWidgets('girando le rotelle si sceglie, senza toccare le preferenze', (
      tester,
    ) async {
      await showScreen(tester);

      await tester.drag(
        find.byKey(orientationTopWheelKey),
        const Offset(0, -orientationWheelItemExtent),
      );
      await tester.pumpAndSettle();

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
      expect(preference.current, Orientation.standard);
    });

    testWidgets('la scelta si vede e non cambia le preferenze', (tester) async {
      await showScreen(tester);

      await chooseOrientation(tester, _yellowTop());

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
      expect(preference.current, Orientation.standard);
    });

    testWidgets('senza il cubo connesso il tocco avvisa e non parte', (
      tester,
    ) async {
      await showScreen(tester);

      await tap(tester, _startKey);

      expect(
        find.text(AppStrings.transcriptionCubeNotConnected),
        findsOneWidget,
      );
      expect(find.byKey(_startKey), findsOneWidget);
      expect(find.text(AppStrings.transcriptionRecording), findsNothing);
    });
  });

  group('TranscriptionScreen: in corso', () {
    testWidgets('dopo il tocco aspetta le mosse', (tester) async {
      await showScreen(tester);
      await connectCube(tester);

      await tap(tester, _startKey);

      expect(find.text(AppStrings.transcriptionRecording), findsOneWidget);
      expect(find.text(AppStrings.transcriptionWaiting), findsOneWidget);
      expect(find.text(AppStrings.transcriptionMoveCount(0)), findsOneWidget);
      expect(find.byKey(_finishKey), findsOneWidget);
      expect(find.byKey(_startKey), findsNothing);
    });

    testWidgets('il testo cresce con le mosse, unite per faccia', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester);
      await tap(tester, _startKey);

      await userMoves(tester, 'R');
      expect(transcript(tester), 'R');
      expect(find.text(AppStrings.transcriptionWaiting), findsNothing);
      expect(find.text(AppStrings.transcriptionMoveCount(1)), findsOneWidget);

      await userMoves(tester, 'R', from: 2000);
      expect(transcript(tester), 'R2');
      expect(find.text(AppStrings.transcriptionMoveCount(1)), findsOneWidget);

      await userMoves(tester, "U F'", from: 3000);
      expect(transcript(tester), "R2 U F'");
      expect(find.text(AppStrings.transcriptionMoveCount(3)), findsOneWidget);
    });

    testWidgets("non si sceglie l'orientamento e non c'è la tastiera", (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester);

      await tap(tester, _startKey);

      expect(find.byKey(_pickerKey), findsNothing);
      expect(find.byType(NotationInput), findsNothing);
      expect(find.byType(CopyButton), findsNothing);
    });

    testWidgets("scrive con i nomi dell'orientamento scelto", (tester) async {
      await showScreen(tester);
      await connectCube(tester);
      await chooseOrientation(tester, _yellowTop());
      await tap(tester, _startKey);

      await userMoves(tester, "D L D' L'");

      expect(transcript(tester), "U R U' R'");
    });
  });

  group('TranscriptionScreen: finita', () {
    testWidgets('mostra il testo, la tastiera e i pulsanti', (tester) async {
      await showScreen(tester);

      await record(tester, 'R U');

      expect(find.text(AppStrings.transcriptionFinished), findsOneWidget);
      expect(find.text(AppStrings.transcriptionStopped), findsNothing);
      expect(transcript(tester), 'R U');
      expect(find.text(AppStrings.transcriptionMoveCount(2)), findsOneWidget);
      expect(find.byType(NotationInput), findsOneWidget);
      expect(keyboard(tester), 'R U');
      expect(find.byKey(_rewriteKey), findsOneWidget);
      expect(find.byKey(_newKey), findsOneWidget);
      expect(find.byKey(_finishKey), findsNothing);
    });

    testWidgets('il testo si copia negli appunti', (tester) async {
      await showScreen(tester);
      await record(tester, 'R U');

      await tap(tester, _copyKey);

      expect(clipboard.last, 'R U');
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets("senza mosse non c'è niente da copiare", (tester) async {
      await showScreen(tester);

      await record(tester, '');

      expect(find.text(AppStrings.transcriptionEmpty), findsOneWidget);
      expect(find.byType(CopyButton), findsNothing);
      expect(find.text(AppStrings.transcriptionMoveCount(0)), findsOneWidget);
    });

    testWidgets('se il cubo si disconnette la trascrizione si chiude', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester);
      await tap(tester, _startKey);
      await userMoves(tester, 'R U');

      connection.dropConnection();
      await refresh(tester);

      expect(find.text(AppStrings.transcriptionStopped), findsOneWidget);
      expect(transcript(tester), 'R U');
      expect(find.byType(NotationInput), findsOneWidget);
    });
  });

  group('TranscriptionScreen: riscrittura', () {
    testWidgets('una scrittura equivalente prende il posto del testo', (
      tester,
    ) async {
      await showScreen(tester);
      await record(tester, "D B U B' U' D'");
      expect(transcript(tester), "D B U B' U' D'");

      await tap(tester, _keyboardClearKey);
      await type(tester, _wideSexyKeys);
      await tap(tester, _rewriteKey);

      expect(transcript(tester), "Uw R U R' U' Uw'");
      expect(
        find.text(AppStrings.transcriptionRewriteAccepted),
        findsOneWidget,
      );
      expect(find.text(AppStrings.transcriptionMoveCount(6)), findsOneWidget);
    });

    testWidgets('il testo riscritto si copia', (tester) async {
      await showScreen(tester);
      await record(tester, "D B U B' U' D'");
      await tap(tester, _keyboardClearKey);
      await type(tester, _wideSexyKeys);
      await tap(tester, _rewriteKey);

      await tap(tester, _copyKey);

      expect(clipboard.last, "Uw R U R' U' Uw'");
    });

    testWidgets('una scrittura non equivalente non cambia il testo', (
      tester,
    ) async {
      await showScreen(tester);
      await record(tester, 'R U');
      await tap(tester, _keyboardClearKey);
      await type(tester, [NotationKey.right, NotationKey.down]);

      await tap(tester, _rewriteKey);

      expect(transcript(tester), 'R U');
      expect(
        find.text(AppStrings.transcriptionRewriteNotEquivalent),
        findsOneWidget,
      );
      expect(find.text(AppStrings.transcriptionRewriteAccepted), findsNothing);
    });

    testWidgets("applicare il testo com'è lo accetta", (tester) async {
      await showScreen(tester);
      await record(tester, 'R U');

      await tap(tester, _rewriteKey);

      expect(transcript(tester), 'R U');
      expect(
        find.text(AppStrings.transcriptionRewriteAccepted),
        findsOneWidget,
      );
    });

    testWidgets("l'esito sparisce quando si cambia il testo della tastiera", (
      tester,
    ) async {
      await showScreen(tester);
      await record(tester, 'R U');
      await tap(tester, _rewriteKey);
      expect(
        find.text(AppStrings.transcriptionRewriteAccepted),
        findsOneWidget,
      );

      await type(tester, [NotationKey.front]);

      expect(find.text(AppStrings.transcriptionRewriteAccepted), findsNothing);
      expect(keyboard(tester), 'R U F');
      expect(transcript(tester), 'R U');
    });

    testWidgets("anche l'esito di un rifiuto sparisce se si cambia il testo", (
      tester,
    ) async {
      await showScreen(tester);
      await record(tester, 'R U');
      await tap(tester, _keyboardClearKey);
      await tap(tester, _rewriteKey);
      expect(
        find.text(AppStrings.transcriptionRewriteNotEquivalent),
        findsOneWidget,
      );

      await type(tester, [NotationKey.right]);

      expect(
        find.text(AppStrings.transcriptionRewriteNotEquivalent),
        findsNothing,
      );
    });
  });

  group('TranscriptionScreen: nuova trascrizione e uscita', () {
    testWidgets('una nuova trascrizione torna a riposo, vuota', (tester) async {
      await showScreen(tester);
      await connectCube(tester);
      await chooseOrientation(tester, _yellowTop());
      await tap(tester, _startKey);
      await userMoves(tester, 'D');
      await tap(tester, _finishKey);

      await tap(tester, _newKey);

      expect(find.byKey(_startKey), findsOneWidget);
      expect(find.byType(NotationInput), findsNothing);
      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);

      await tap(tester, _startKey);

      expect(find.text(AppStrings.transcriptionWaiting), findsOneWidget);
    });

    testWidgets('uscire a trascrizione in corso la toglie', (tester) async {
      await showScreen(tester, home: const _Opener());
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();
      await connectCube(tester);
      await tap(tester, _startKey);
      await userMoves(tester, 'R U');
      expect(transcript(tester), 'R U');

      await tester.pageBack();
      await tester.pumpAndSettle();
      await userMoves(tester, 'F', from: 5000);
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      expect(find.byKey(_startKey), findsOneWidget);
      await tap(tester, _startKey);
      expect(find.text(AppStrings.transcriptionWaiting), findsOneWidget);
    });
  });

  group('una sola attività sulle mosse alla volta', () {
    /// Controlla che la schermata non offra un modo per passare a un'altra
    /// sezione: né barra in basso, né menu laterale, né schede.
    void expectNoNavigationBar(WidgetTester tester) {
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    }

    /// Controlla che non compaia il titolo di nessun'altra sezione.
    void expectNoOtherSection() {
      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionTranscription) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
    }

    testWidgets('in nessuna fase ci sono barra in basso, menu o schede', (
      tester,
    ) async {
      await showScreen(tester);
      expectNoNavigationBar(tester);

      await connectCube(tester);
      await tap(tester, _startKey);
      expectNoNavigationBar(tester);

      await userMoves(tester, 'R');
      await tap(tester, _finishKey);
      expectNoNavigationBar(tester);
    });

    testWidgets('in nessuna fase si vede un collegamento ad altre sezioni', (
      tester,
    ) async {
      await showScreen(tester);
      expectNoOtherSection();

      await connectCube(tester);
      await tap(tester, _startKey);
      expectNoOtherSection();

      await userMoves(tester, 'R');
      await tap(tester, _finishKey);
      expectNoOtherSection();
    });

    testWidgets('non ha il collegamento alla connessione né Cubo risolto', (
      tester,
    ) async {
      await showScreen(tester);
      await connectCube(tester);
      await tap(tester, _startKey);
      await userMoves(tester, 'R');
      await tap(tester, _finishKey);

      expect(find.text(AppStrings.connectionOpen), findsNothing);
      expect(find.text(AppStrings.connectionSolved), findsNothing);
    });

    testWidgets('dalla schermata iniziale la sezione si apre', (tester) async {
      await showScreen(tester, home: const HomeScreen());

      await tester.tap(find.text(AppStrings.sectionTranscription));
      await tester.pumpAndSettle();

      expect(find.byType(TranscriptionScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('per tornare alla schermata iniziale bisogna chiuderla', (
      tester,
    ) async {
      await showScreen(tester, home: const HomeScreen());
      await tester.tap(find.text(AppStrings.sectionTranscription));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(TranscriptionScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('TranscriptionScreen: schermo stretto', () {
    testWidgets('in nessuna fase esce dallo spazio a 320 pixel', (
      tester,
    ) async {
      await showScreen(tester, width: 320);
      expect(tester.takeException(), isNull);

      await connectCube(tester);
      await tap(tester, _startKey);
      await userMoves(tester, tPermNotation);
      expect(tester.takeException(), isNull);

      await tap(tester, _finishKey);
      expect(tester.takeException(), isNull);
      expect(find.byType(NotationInput), findsOneWidget);
    });
  });
}
