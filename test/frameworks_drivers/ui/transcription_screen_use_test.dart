import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/transcription_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _startKey = ValueKey('transcription-start');
const _finishKey = ValueKey('transcription-finish');
const _useKey = ValueKey('transcription-use');
const _newKey = ValueKey('transcription-new');
const _rewriteKey = ValueKey('transcription-rewrite');

/// Una schermata da cui si apre quella della trascrizione, con o senza il
/// pulsante per usare il testo; [onResult] riceve ciò che la trascrizione dà
/// quando si chiude (null se si esce senza usare il testo).
class _Opener extends StatelessWidget {
  const _Opener({required this.offerUse, required this.onResult});

  final bool offerUse;
  final void Function(String? text) onResult;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async {
            final navigator = Navigator.of(context);
            final text = await navigator.push(
              MaterialPageRoute<String>(
                builder: (_) => TranscriptionScreen(offerUse: offerUse),
              ),
            );
            onResult(text);
          },
          child: const Text('Apri'),
        ),
      ),
    );
  }
}

void main() {
  late FakeCubeConnection connection;
  late List<String?> results;

  setUp(() {
    connection = FakeCubeConnection();
    results = [];
  });

  /// La trascrizione aperta da una schermata, con il cubo finto.
  Future<void> showTranscription(
    WidgetTester tester, {
    required bool offerUse,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
        child: MaterialApp(
          home: _Opener(offerUse: offerUse, onResult: results.add),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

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

  /// Connette il cubo, avvia la trascrizione, esegue [notation] e la finisce.
  Future<void> record(WidgetTester tester, String notation) async {
    await connectCube(tester);
    await tapKey(tester, _startKey);
    await userMoves(tester, notation);
    await tapKey(tester, _finishKey);
  }

  group('TranscriptionScreen: usare il testo', () {
    testWidgets("senza offerUse il pulsante non c'è", (tester) async {
      await showTranscription(tester, offerUse: false);

      await record(tester, 'R U');

      expect(find.byKey(_useKey), findsNothing);
      expect(find.text(AppStrings.transcriptionUse), findsNothing);
    });

    testWidgets("con offerUse a trascrizione finita il pulsante c'è", (
      tester,
    ) async {
      await showTranscription(tester, offerUse: true);

      await record(tester, 'R U');

      expect(find.byKey(_useKey), findsOneWidget);
      expect(find.text(AppStrings.transcriptionUse), findsOneWidget);
    });

    testWidgets("a riposo il pulsante non c'è", (tester) async {
      await showTranscription(tester, offerUse: true);

      expect(find.byKey(_startKey), findsOneWidget);
      expect(find.byKey(_useKey), findsNothing);
    });

    testWidgets("in corso il pulsante non c'è", (tester) async {
      await showTranscription(tester, offerUse: true);
      await connectCube(tester);

      await tapKey(tester, _startKey);
      await userMoves(tester, 'R U');

      expect(find.byKey(_finishKey), findsOneWidget);
      expect(find.byKey(_useKey), findsNothing);
    });

    testWidgets("senza mosse trascritte il pulsante non c'è", (tester) async {
      await showTranscription(tester, offerUse: true);

      await record(tester, '');

      expect(find.byKey(_newKey), findsOneWidget);
      expect(find.byKey(_useKey), findsNothing);
    });

    testWidgets('il tocco chiude la schermata dando il testo', (tester) async {
      await showTranscription(tester, offerUse: true);
      await record(tester, 'R U');

      await tapKey(tester, _useKey);

      expect(find.byType(TranscriptionScreen), findsNothing);
      expect(results, ['R U']);
    });

    testWidgets('con offerUse non ci sono né tastiera né riscrittura', (
      tester,
    ) async {
      await showTranscription(tester, offerUse: true);

      await record(tester, 'R U');

      expect(find.byType(NotationInput), findsNothing);
      expect(find.byKey(_rewriteKey), findsNothing);
      expect(find.text(AppStrings.transcriptionRewriteHint), findsNothing);
      expect(find.text(AppStrings.transcriptionUseHint), findsOneWidget);
    });

    testWidgets('senza offerUse la riscrittura resta uguale', (tester) async {
      await showTranscription(tester, offerUse: false);

      await record(tester, 'R U');

      expect(find.byType(NotationInput), findsOneWidget);
      expect(find.byKey(_rewriteKey), findsOneWidget);
      expect(find.text(AppStrings.transcriptionRewriteHint), findsOneWidget);
      expect(find.text(AppStrings.transcriptionUseHint), findsNothing);
    });

    testWidgets('il testo dato è quello scritto dal servizio', (tester) async {
      await showTranscription(tester, offerUse: true);
      await record(tester, "D B U B' U' D'");

      await tapKey(tester, _useKey);

      expect(results, ["D B U B' U' D'"]);
    });

    testWidgets('uscire senza usare il testo non dà niente', (tester) async {
      await showTranscription(tester, offerUse: true);
      await record(tester, 'R U');

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(results, [null]);
    });
  });
}
