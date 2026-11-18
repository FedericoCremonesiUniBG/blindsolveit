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

import '../../fixtures/fake_clipboard.dart';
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

List<ReviewMove> _moves({
  Set<int> flagged = const {1},
  List<String> notations = _notations,
}) => [
  for (var index = 0; index < notations.length; index++)
    ReviewMove(
      index: index,
      notation: notations[index],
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
  List<String> notations = _notations,
}) => SolveReviewState(
  id: 1,
  savedAt: DateTime.utc(2026, 11, 12),
  result: _result,
  moves: _moves(flagged: flagged, notations: notations),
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
      expect(background(2), colors.errorContainer);

      player.goTo(3);
      await tester.pump();

      expect(background(0), isNull);
      expect(background(1), colors.secondaryContainer);
      expect(background(2), colors.errorContainer);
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

  group('ReviewMovesView: parti dei blocchi', () {
    /// Un blocco di spigoli B con tutte le quattro mosse, diviso in setup (la
    /// prima), algoritmo (la seconda e la terza) e undo del setup (l'ultima).
    List<ReviewBlock> split() => [
      const ReviewBlock(
        index: 0,
        kind: BlockKind.edge,
        letter: 'B',
        firstMove: 0,
        endMove: 4,
        start: Duration.zero,
        duration: Duration(seconds: 2),
        parts: [
          ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 1),
          ReviewBlockPart(part: BlockPart.algorithm, firstMove: 1, endMove: 3),
          ReviewBlockPart(part: BlockPart.undo, firstMove: 3, endMove: 4),
        ],
      ),
    ];

    Finder part(String name) => find.byKey(ValueKey('review-part-0-$name'));

    testWidgets('un blocco diviso mostra setup, algoritmo e undo del setup', (
      tester,
    ) async {
      await showView(tester, _review(blocks: split()));

      expect(find.text(AppStrings.reviewPartSetup), findsOneWidget);
      expect(find.text(AppStrings.reviewPartAlgorithm), findsOneWidget);
      expect(find.text(AppStrings.reviewPartUndo), findsOneWidget);
      expect(find.text('Undo setup'), findsOneWidget);
      expect(part('setup'), findsOneWidget);
      expect(part('algorithm'), findsOneWidget);
      expect(part('undo'), findsOneWidget);
    });

    testWidgets('ogni parte ha le sue mosse, in ordine', (tester) async {
      await showView(tester, _review(blocks: split()));

      expect(
        find.descendant(of: part('setup'), matching: moveKey(0)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: part('algorithm'), matching: moveKey(1)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: part('algorithm'), matching: moveKey(2)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: part('undo'), matching: moveKey(3)),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('review-move-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-move-3')), findsOneWidget);
    });

    testWidgets("le parti stanno una sotto l'altra, in ordine", (tester) async {
      await showView(tester, _review(blocks: split()));

      double top(Finder finder) => tester.getTopLeft(finder).dy;

      expect(top(part('setup')), lessThan(top(part('algorithm'))));
      expect(top(part('algorithm')), lessThan(top(part('undo'))));
    });

    testWidgets('una parte senza mosse non compare', (tester) async {
      final blocks = [
        const ReviewBlock(
          index: 0,
          kind: BlockKind.edge,
          letter: 'A',
          isShortcut: true,
          firstMove: 0,
          endMove: 4,
          start: Duration.zero,
          duration: Duration(seconds: 2),
          parts: [
            ReviewBlockPart(
              part: BlockPart.algorithm,
              firstMove: 0,
              endMove: 3,
            ),
            ReviewBlockPart(part: BlockPart.undo, firstMove: 3, endMove: 4),
          ],
        ),
      ];

      await showView(tester, _review(blocks: blocks));

      expect(find.text(AppStrings.reviewPartSetup), findsNothing);
      expect(part('setup'), findsNothing);
      expect(part('algorithm'), findsOneWidget);
      expect(part('undo'), findsOneWidget);
    });

    testWidgets('un blocco senza divisione non ha i nomi delle parti', (
      tester,
    ) async {
      await showView(tester, _review());

      expect(find.text(AppStrings.reviewPartSetup), findsNothing);
      expect(find.text(AppStrings.reviewPartAlgorithm), findsNothing);
      expect(find.text(AppStrings.reviewPartUndo), findsNothing);
    });

    testWidgets('le mosse di una parte si toccano e restano in evidenza', (
      tester,
    ) async {
      await showView(tester, _review(blocks: split()));
      final colors = colorsOf(tester);

      await tester.tap(moveKey(2));
      await tester.pump();

      expect(player.position, 3);
      expect(decorationOf(tester, 1).color, colors.errorContainer);
      expect(decorationOf(tester, 2).border, isNotNull);
      expect(decorationOf(tester, 1).border, isNull);
    });

    testWidgets('toccare il titolo del blocco diviso porta al suo inizio', (
      tester,
    ) async {
      await showView(tester, _review(blocks: split()));
      player.goTo(4);
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('review-block-title-0')));
      await tester.pump();

      expect(player.position, 0);
    });
  });

  group('ReviewMovesView: copia', () {
    late FakeClipboard clipboard;

    setUp(() {
      clipboard = FakeClipboard();
    });

    Future<void> tapCopy(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }

    testWidgets("c'è un'icona che copia tutte le mosse eseguite", (
      tester,
    ) async {
      clipboard.install(tester);
      await showView(tester, _review());

      await tapCopy(tester, 'review-copy-moves');

      expect(clipboard.copied, ["U R U' F"]);
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets('anche senza blocchi si copiano le mosse', (tester) async {
      clipboard.install(tester);
      await showView(tester, _review(blocks: const []));

      await tapCopy(tester, 'review-copy-moves');

      expect(clipboard.copied, ["U R U' F"]);
    });

    testWidgets('ogni blocco ha la sua icona di copia', (tester) async {
      await showView(tester, _review());

      for (var index = 0; index < 3; index++) {
        expect(
          find.byKey(ValueKey('review-copy-block-$index')),
          findsOneWidget,
        );
      }
      expect(find.byKey(const ValueKey('review-copy-block-3')), findsNothing);
    });

    testWidgets('un blocco si copia con il nome e le mosse', (tester) async {
      clipboard.install(tester);
      await showView(tester, _review());

      await tapCopy(tester, 'review-copy-block-0');

      expect(clipboard.copied, ['Spigoli: B\nU R']);
    });

    testWidgets('anche un tratto non riconosciuto si copia', (tester) async {
      clipboard.install(tester);
      await showView(tester, _review());

      await tapCopy(tester, 'review-copy-block-2');

      expect(clipboard.copied, ['Mosse non riconosciute\nF']);
    });

    testWidgets('un blocco diviso si copia con le sue parti', (tester) async {
      clipboard.install(tester);
      final blocks = [
        const ReviewBlock(
          index: 0,
          kind: BlockKind.edge,
          letter: 'B',
          firstMove: 0,
          endMove: 4,
          start: Duration.zero,
          duration: Duration(seconds: 2),
          parts: [
            ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 1),
            ReviewBlockPart(
              part: BlockPart.algorithm,
              firstMove: 1,
              endMove: 3,
            ),
            ReviewBlockPart(part: BlockPart.undo, firstMove: 3, endMove: 4),
          ],
        ),
      ];
      await showView(tester, _review(blocks: blocks));

      await tapCopy(tester, 'review-copy-block-0');

      expect(clipboard.copied, [
        "Spigoli: B\nSetup: U\nAlgoritmo: R U'\nUndo setup: F",
      ]);
    });

    testWidgets('copiare un blocco non sposta la riproduzione', (tester) async {
      clipboard.install(tester);
      await showView(tester, _review());
      player.goTo(3);
      await tester.pump();

      await tapCopy(tester, 'review-copy-block-1');

      expect(player.position, 3);
    });

    testWidgets('senza blocchi non ci sono icone per blocco', (tester) async {
      await showView(tester, _review(blocks: const []));

      expect(find.byKey(const ValueKey('review-copy-block-0')), findsNothing);
      expect(find.byKey(const ValueKey('review-copy-moves')), findsOneWidget);
    });
  });

  group('ReviewMovesView: mezzi giri', () {
    /// Quattro mosse con un mezzo giro in testa: `L' L' R U`.
    const half = ["L'", "L'", 'R', 'U'];

    Future<void> showHalf(
      WidgetTester tester, {
      List<ReviewBlock> blocks = const [],
      Set<int> flagged = const {},
      List<String> notations = half,
    }) => showView(
      tester,
      _review(blocks: blocks, flagged: flagged, notations: notations),
    );

    String chipText(WidgetTester tester, int index) => tester
        .widget<Text>(
          find.descendant(of: moveKey(index), matching: find.byType(Text)),
        )
        .data!;

    testWidgets('due quarti di giro uguali si leggono come un mezzo giro', (
      tester,
    ) async {
      await showHalf(tester);

      expect(chipText(tester, 0), 'L2');
      expect(moveKey(1), findsNothing);
      expect(chipText(tester, 2), 'R');
      expect(chipText(tester, 3), 'U');
    });

    testWidgets('anche due quarti orari diventano un mezzo giro', (
      tester,
    ) async {
      await showHalf(tester, notations: const ['R', 'R', 'U', 'F']);

      expect(chipText(tester, 0), 'R2');
      expect(find.text("R'"), findsNothing);
    });

    testWidgets('due giri che si annullano restano separati', (tester) async {
      await showHalf(tester, notations: const ['R', "R'", 'U', 'F']);

      expect(chipText(tester, 0), 'R');
      expect(chipText(tester, 1), "R'");
    });

    testWidgets('toccare un mezzo giro porta la riproduzione dopo di lui', (
      tester,
    ) async {
      await showHalf(tester);

      await tester.tap(moveKey(0));
      await tester.pump();

      expect(player.position, 2);
    });

    testWidgets("il bordo c'è con una qualunque delle due mosse mostrate", (
      tester,
    ) async {
      await showHalf(tester);

      player.goTo(1);
      await tester.pump();
      expect(decorationOf(tester, 0).border, isNotNull);

      player.goTo(2);
      await tester.pump();
      expect(decorationOf(tester, 0).border, isNotNull);
      expect(decorationOf(tester, 2).border, isNull);

      player.goTo(3);
      await tester.pump();
      expect(decorationOf(tester, 0).border, isNull);
      expect(decorationOf(tester, 2).border, isNotNull);
    });

    testWidgets('una sola mossa in evidenza evidenzia tutto il mezzo giro', (
      tester,
    ) async {
      await showHalf(tester, flagged: const {1});

      expect(decorationOf(tester, 0).color, colorsOf(tester).errorContainer);
      expect(decorationOf(tester, 2).color, isNull);
    });

    testWidgets('anche dentro le parti di un blocco', (tester) async {
      final blocks = [
        const ReviewBlock(
          index: 0,
          kind: BlockKind.edge,
          letter: 'B',
          firstMove: 0,
          endMove: 4,
          start: Duration.zero,
          duration: Duration(seconds: 1),
          parts: [
            ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 2),
            ReviewBlockPart(
              part: BlockPart.algorithm,
              firstMove: 2,
              endMove: 4,
            ),
          ],
        ),
      ];

      await showHalf(tester, blocks: blocks);

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-part-0-setup')),
          matching: find.text('L2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('un blocco copiato ha il mezzo giro', (tester) async {
      final clipboard = FakeClipboard()..install(tester);
      final blocks = [
        const ReviewBlock(
          index: 0,
          kind: BlockKind.edge,
          letter: 'B',
          firstMove: 0,
          endMove: 4,
          start: Duration.zero,
          duration: Duration(seconds: 1),
          parts: [
            ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 2),
            ReviewBlockPart(
              part: BlockPart.algorithm,
              firstMove: 2,
              endMove: 4,
            ),
          ],
        ),
      ];
      await showHalf(tester, blocks: blocks);

      await tester.tap(find.byKey(const ValueKey('review-copy-block-0')));
      await tester.pump();

      expect(clipboard.copied, ['Spigoli: B\nSetup: L2\nAlgoritmo: R U']);
    });

    testWidgets('anche le mosse eseguite copiate hanno il mezzo giro', (
      tester,
    ) async {
      final clipboard = FakeClipboard()..install(tester);
      await showHalf(tester);

      await tester.tap(find.byKey(const ValueKey('review-copy-moves')));
      await tester.pump();

      expect(clipboard.copied, ['L2 R U']);
    });
  });

  group('ReviewMovesView: tratti non riconosciuti in rosso', () {
    Color? background(WidgetTester tester, int block) =>
        tester.widget<Card>(blockCard(block)).color;

    testWidgets('la scheda del tratto non riconosciuto è rossa', (
      tester,
    ) async {
      await showView(tester, _review());

      final colors = colorsOf(tester);
      expect(background(tester, 2), colors.errorContainer);
      expect(background(tester, 0), isNull);
      expect(background(tester, 1), isNull);
    });

    testWidgets('anche con la riproduzione dentro resta rossa, con il bordo', (
      tester,
    ) async {
      await showView(tester, _review());
      player.goTo(4);
      await tester.pump();

      final card = tester.widget<Card>(blockCard(2));
      final shape = card.shape! as RoundedRectangleBorder;

      expect(card.color, colorsOf(tester).errorContainer);
      expect(shape.side.color, colorsOf(tester).primary);
      expect(tester.widget<Card>(blockCard(0)).shape, isNull);
    });

    testWidgets('senza la riproduzione dentro la scheda non ha il bordo', (
      tester,
    ) async {
      await showView(tester, _review());

      expect(tester.widget<Card>(blockCard(2)).shape, isNull);
    });

    testWidgets('il titolo ha i colori adatti allo sfondo rosso', (
      tester,
    ) async {
      await showView(tester, _review());

      final colors = colorsOf(tester);
      final title = tester.widget<Text>(
        find.text(AppStrings.reviewBlockUnrecognized),
      );
      final other = tester.widget<Text>(
        find.text(AppStrings.reviewBlockEdge('B')),
      );

      expect(title.style?.color, colors.onErrorContainer);
      expect(other.style?.color, isNot(colors.onErrorContainer));
    });

    testWidgets('le mosse in evidenza hanno lo sfondo pieno, non chiaro', (
      tester,
    ) async {
      await showView(tester, _review(flagged: const {1, 3}));

      final colors = colorsOf(tester);
      expect(decorationOf(tester, 3).color, colors.error);
      expect(decorationOf(tester, 1).color, colors.errorContainer);
    });
  });

  group('ReviewMovesView: schede compatte', () {
    testWidgets('il nome di una parte sta sulla riga delle sue mosse', (
      tester,
    ) async {
      final blocks = [
        const ReviewBlock(
          index: 0,
          kind: BlockKind.edge,
          letter: 'B',
          firstMove: 0,
          endMove: 4,
          start: Duration.zero,
          duration: Duration(seconds: 2),
          parts: [
            ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 1),
            ReviewBlockPart(
              part: BlockPart.algorithm,
              firstMove: 1,
              endMove: 3,
            ),
            ReviewBlockPart(part: BlockPart.undo, firstMove: 3, endMove: 4),
          ],
        ),
      ];
      await showView(tester, _review(blocks: blocks));

      double centerOf(Finder finder) => tester.getCenter(finder).dy;

      expect(
        centerOf(find.text(AppStrings.reviewPartSetup)),
        closeTo(centerOf(moveKey(0)), 1),
      );
      expect(
        centerOf(find.text(AppStrings.reviewPartAlgorithm)),
        closeTo(centerOf(moveKey(1)), 1),
      );
      expect(
        centerOf(find.text(AppStrings.reviewPartUndo)),
        closeTo(centerOf(moveKey(3)), 1),
      );
    });

    testWidgets('con posto il titolo e i tempi stanno sulla stessa riga', (
      tester,
    ) async {
      await showView(tester, _review());
      await tester.binding.setSurfaceSize(const Size(1200, 3000));
      await tester.pump();

      final title = find.text(AppStrings.reviewBlockEdge('B'));
      final timing = find.text(AppStrings.reviewBlockTiming('0.0', '1.2'));

      expect(
        tester.getCenter(title).dy,
        closeTo(tester.getCenter(timing).dy, 1),
      );
      expect(
        tester.getTopLeft(timing).dx,
        greaterThan(tester.getTopRight(title).dx),
      );
    });

    testWidgets('con poco posto i tempi vanno sotto il titolo', (tester) async {
      await showView(tester, _review());
      await tester.binding.setSurfaceSize(const Size(260, 3000));
      await tester.pump();

      final title = find.text(AppStrings.reviewBlockEdge('B'));
      final timing = find.text(AppStrings.reviewBlockTiming('0.0', '1.2'));

      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(timing).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
      );
    });

    testWidgets('le schede sono vicine: poco spazio tra una e la seguente', (
      tester,
    ) async {
      await showView(tester, _review());

      final gap =
          tester.getTopLeft(blockCard(1)).dy -
          tester.getBottomLeft(blockCard(0)).dy;

      expect(gap, lessThanOrEqualTo(4.5));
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
