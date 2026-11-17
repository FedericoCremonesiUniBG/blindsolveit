import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_moves_view.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/review_attempts.dart';

/// Un esito qualunque per costruire lo stato.
const _result = AttemptResult(
  outcome: Outcome.dnf,
  memoTime: Duration(seconds: 1),
  executionTime: Duration(seconds: 12),
  totalTime: Duration(seconds: 13),
);

/// Le quattro mosse di prova, `U R U' F`, con la seconda in evidenza.
const _notations = ['U', 'R', "U'", 'F'];

List<ReviewMove> _moves({Set<int> flagged = const {1}}) => [
  for (var index = 0; index < _notations.length; index++)
    ReviewMove(
      index: index,
      notation: _notations[index],
      elapsed: Duration(milliseconds: 100 * index),
      isFlagged: flagged.contains(index),
    ),
];

/// Tre blocchi: spigoli B (mosse 0 e 1, con un errore), parità con la seconda
/// variante (la mossa 2) e un tratto non riconosciuto (la mossa 3).
List<ReviewBlock> _blocks() => [
  const ReviewBlock(
    index: 0,
    kind: BlockKind.edge,
    letter: 'B',
    firstMove: 0,
    endMove: 2,
    start: Duration.zero,
    duration: Duration(milliseconds: 1200),
    hasError: true,
  ),
  const ReviewBlock(
    index: 1,
    kind: BlockKind.parity,
    variant: 1,
    firstMove: 2,
    endMove: 3,
    start: Duration(milliseconds: 1200),
    duration: Duration(milliseconds: 2500),
  ),
  const ReviewBlock(
    index: 2,
    kind: null,
    firstMove: 3,
    endMove: 4,
    start: Duration(milliseconds: 3700),
    duration: Duration(milliseconds: 300),
  ),
];

SolveReviewState _review({
  List<ReviewBlock>? blocks,
  Set<int> flagged = const {1},
}) => SolveReviewState(
  id: 1,
  savedAt: DateTime.utc(2026, 11, 12),
  result: _result,
  moves: _moves(flagged: flagged),
  blocks: blocks ?? _blocks(),
);

void main() {
  late ReplayPlayer player;

  setUp(() {
    player = ReplayPlayer(
      SolveReplay(Cube3DPresenter(FakeScene3D()), reviewAttempt()),
    );
  });

  tearDown(() => player.dispose());

  Future<void> showView(WidgetTester tester, SolveReviewState review) async {
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReviewMovesView(review: review, player: player),
          ),
        ),
      ),
    );
  }

  Finder moveKey(int index) => find.byKey(ValueKey('review-move-$index'));

  Finder blockCard(int index) => find.byKey(ValueKey('review-block-$index'));

  /// Il Container che disegna la mossa [index].
  BoxDecoration decorationOf(WidgetTester tester, int index) {
    final containers = find.descendant(
      of: moveKey(index),
      matching: find.byType(Container),
    );
    return tester.widget<Container>(containers.first).decoration!
        as BoxDecoration;
  }

  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(ReviewMovesView))).colorScheme;

  group('ReviewMovesView: contenuto', () {
    testWidgets('mostra il titolo e la spiegazione', (tester) async {
      await showView(tester, _review());

      expect(find.text(AppStrings.reviewMovesTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewMovesHint), findsOneWidget);
    });

    testWidgets('mostra un blocco per volta, con il suo nome', (tester) async {
      await showView(tester, _review());

      expect(blockCard(0), findsOneWidget);
      expect(blockCard(1), findsOneWidget);
      expect(blockCard(2), findsOneWidget);
      expect(find.text(AppStrings.reviewBlockEdge('B')), findsOneWidget);
      expect(
        find.text('${AppStrings.reviewBlockParity} (variante 2)'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.reviewBlockUnrecognized), findsOneWidget);
    });

    testWidgets('un blocco di angoli con la scorciatoia lo dice', (
      tester,
    ) async {
      final review = _review(
        blocks: [
          const ReviewBlock(
            index: 0,
            kind: BlockKind.corner,
            letter: 'C',
            isShortcut: true,
            firstMove: 0,
            endMove: 4,
            start: Duration.zero,
            duration: Duration(seconds: 2),
          ),
        ],
      );

      await showView(tester, review);

      expect(find.text('Angoli: C (scorciatoia)'), findsOneWidget);
    });

    testWidgets('di ogni blocco dice quando comincia e quanto dura', (
      tester,
    ) async {
      await showView(tester, _review());

      expect(
        find.text(AppStrings.reviewBlockTiming('0.0', '1.2')),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.reviewBlockTiming('1.2', '2.5')),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.reviewBlockTiming('3.7', '0.3')),
        findsOneWidget,
      );
    });

    testWidgets('mostra le mosse di ogni blocco', (tester) async {
      await showView(tester, _review());

      for (var index = 0; index < _notations.length; index++) {
        expect(
          find.descendant(
            of: moveKey(index),
            matching: find.text(_notations[index]),
          ),
          findsOneWidget,
          reason: 'mossa $index',
        );
      }
      expect(
        find.descendant(of: blockCard(0), matching: moveKey(1)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: blockCard(1), matching: moveKey(2)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: blockCard(2), matching: moveKey(3)),
        findsOneWidget,
      );
    });

    testWidgets("l'icona di avviso c'è solo nel blocco con un errore", (
      tester,
    ) async {
      await showView(tester, _review());

      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
      expect(
        find.descendant(
          of: blockCard(0),
          matching: find.byIcon(Icons.warning_amber),
        ),
        findsOneWidget,
      );
    });

    testWidgets("l'avviso ha una descrizione per chi legge lo schermo", (
      tester,
    ) async {
      await showView(tester, _review());

      final icon = tester.widget<Icon>(find.byIcon(Icons.warning_amber));

      expect(icon.semanticLabel, AppStrings.reviewBlockHasError);
    });
  });

  group('ReviewMovesView: mosse in evidenza', () {
    testWidgets("le mosse dei punti d'errore hanno lo sfondo di errore", (
      tester,
    ) async {
      await showView(tester, _review());

      final colors = colorsOf(tester);
      expect(decorationOf(tester, 1).color, colors.errorContainer);
      expect(decorationOf(tester, 0).color, isNull);
      expect(decorationOf(tester, 2).color, isNull);
    });

    testWidgets('senza mosse segnalate nessuna ha lo sfondo di errore', (
      tester,
    ) async {
      await showView(tester, _review(flagged: const {}));

      for (var index = 0; index < _notations.length; index++) {
        expect(decorationOf(tester, index).color, isNull);
      }
    });

    testWidgets("l'ultima mossa mostrata dalla riproduzione ha il bordo", (
      tester,
    ) async {
      await showView(tester, _review());
      expect(decorationOf(tester, 0).border, isNull);

      player.goTo(2);
      await tester.pump();

      expect(decorationOf(tester, 1).border, isNotNull);
      expect(decorationOf(tester, 0).border, isNull);
      expect(decorationOf(tester, 2).border, isNull);
    });

    testWidgets('il blocco della riproduzione ha lo sfondo del tema', (
      tester,
    ) async {
      await showView(tester, _review());
      final colors = colorsOf(tester);
      Color? background(int block) =>
          tester.widget<Card>(blockCard(block)).color;
      expect(background(0), isNull);

      player.goTo(3);
      await tester.pump();

      expect(background(0), isNull);
      expect(background(1), colors.secondaryContainer);
      expect(background(2), isNull);
    });
  });

  group('ReviewMovesView: tocchi', () {
    testWidgets('toccare un blocco porta la riproduzione al suo inizio', (
      tester,
    ) async {
      await showView(tester, _review());

      await tester.tap(find.byKey(const ValueKey('review-block-title-1')));
      await tester.pump();

      expect(player.position, 2);
    });

    testWidgets('toccare un blocco ferma la riproduzione che corre', (
      tester,
    ) async {
      await showView(tester, _review());
      player.play();

      await tester.tap(find.byKey(const ValueKey('review-block-title-2')));
      await tester.pump();

      expect(player.isPlaying, isFalse);
      expect(player.position, 3);
    });

    testWidgets('toccare una mossa porta la riproduzione dopo quella mossa', (
      tester,
    ) async {
      await showView(tester, _review());

      await tester.tap(moveKey(2));
      await tester.pump();

      expect(player.position, 3);
    });

    testWidgets("toccare l'ultima mossa porta la riproduzione alla fine", (
      tester,
    ) async {
      await showView(tester, _review());

      await tester.tap(moveKey(3));
      await tester.pump();

      expect(player.isAtEnd, isTrue);
    });
  });

  group('ReviewMovesView: senza blocchi', () {
    testWidgets('le mosse stanno in un gruppo solo, senza schede', (
      tester,
    ) async {
      await showView(tester, _review(blocks: const []));

      expect(find.byType(Card), findsNothing);
      for (var index = 0; index < _notations.length; index++) {
        expect(moveKey(index), findsOneWidget);
      }
    });

    testWidgets('anche così una mossa toccata porta la riproduzione', (
      tester,
    ) async {
      await showView(tester, _review(blocks: const []));

      await tester.tap(moveKey(1));
      await tester.pump();

      expect(player.position, 2);
    });

    testWidgets('anche così le mosse in errore sono in evidenza', (
      tester,
    ) async {
      await showView(tester, _review(blocks: const []));

      expect(decorationOf(tester, 1).color, colorsOf(tester).errorContainer);
    });
  });
}
