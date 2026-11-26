import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_analysis_view.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

import '../../fixtures/fake_clipboard.dart';

/// Un esito con l'esito [outcome] e tempi qualunque.
AttemptResult _result(Outcome outcome) => AttemptResult(
  outcome: outcome,
  memoTime: const Duration(seconds: 1),
  executionTime: const Duration(seconds: 12),
  totalTime: const Duration(seconds: 13),
);

/// Uno stato di prova con l'esito [outcome] e il resto dato.
SolveReviewState _review(
  Outcome outcome, {
  List<ReviewMove> moves = const [],
  List<ErrorHypothesis> hypotheses = const [],
  PlusTwoEvidence? plusTwo,
  bool isExplained = true,
}) => SolveReviewState(
  id: 1,
  savedAt: DateTime.utc(2026, 11, 12),
  result: _result(outcome),
  moves: moves,
  hypotheses: hypotheses,
  plusTwo: plusTwo,
  isExplained: isExplained,
);

ReviewLetter _match(String letter, {int? firstMove}) => ReviewLetter(
  kind: LetterEditKind.match,
  expected: letter,
  observed: letter,
  segmentIndex: firstMove == null ? null : 0,
  firstMove: firstMove,
);

/// Delle lettere di prova: per gli spigoli una giusta, una sbagliata (con il
/// blocco), una mancante e una in più; per gli angoli una non riconosciuta.
ReviewLetters _letters({
  bool parityExpected = false,
  int parityPerformed = 0,
  int? parityFirstMove,
}) {
  return ReviewLetters(
    edges: [
      _match('A', firstMove: 0),
      const ReviewLetter(
        kind: LetterEditKind.substitution,
        expected: 'B',
        observed: 'D',
        segmentIndex: 1,
        firstMove: 6,
      ),
      const ReviewLetter(kind: LetterEditKind.missing, expected: 'C'),
      const ReviewLetter(
        kind: LetterEditKind.extra,
        observed: 'E',
        segmentIndex: 2,
        firstMove: 12,
      ),
    ],
    corners: [
      const ReviewLetter(kind: LetterEditKind.unrecognized, expected: 'F'),
    ],
    parityExpected: parityExpected,
    parityPerformed: parityPerformed,
    parityFirstMove: parityFirstMove,
  );
}

/// Delle lettere tutte giuste, con la parità giusta.
ReviewLetters _exactLetters() => ReviewLetters(
  edges: [_match('A', firstMove: 0)],
  corners: [_match('B', firstMove: 4)],
  parityExpected: false,
  parityPerformed: 0,
);

void main() {
  Future<void> show(WidgetTester tester, Widget view) async {
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: view)),
      ),
    );
  }

  ColorScheme colorsOf(WidgetTester tester, Type type) =>
      Theme.of(tester.element(find.byType(type))).colorScheme;

  group('ReviewLettersView', () {
    testWidgets('mostra il titolo e le tre sezioni', (tester) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      expect(find.text('Lettere e parità'), findsOneWidget);
      expect(find.text(AppStrings.reviewLettersTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewLettersEdges), findsOneWidget);
      expect(find.text(AppStrings.reviewLettersParity), findsOneWidget);
      expect(find.text(AppStrings.reviewLettersCorners), findsOneWidget);
    });

    testWidgets('scrive ogni lettera come è andata', (tester) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      expect(find.text('A: giusta'), findsOneWidget);
      expect(find.text('Attesa B, eseguita D'), findsOneWidget);
      expect(find.text('Attesa C, non eseguita'), findsOneWidget);
      expect(find.text('Eseguita E, non prevista'), findsOneWidget);
      expect(find.text('Attesa F, blocco non riconosciuto'), findsOneWidget);
    });

    testWidgets('ogni riga ha la chiave del suo tipo e del suo posto', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      for (var index = 0; index < 4; index++) {
        expect(find.byKey(ValueKey('review-edge-$index')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('review-corner-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-corner-1')), findsNothing);
    });

    testWidgets('le differenze sono in evidenza, le lettere giuste no', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      final colors = colorsOf(tester, ReviewLettersView);
      final wrong = tester.widget<Text>(find.text('Attesa B, eseguita D'));
      expect(wrong.style?.color, colors.error);
      expect(wrong.style?.fontWeight, FontWeight.bold);
      final right = tester.widget<Text>(find.text('A: giusta'));
      expect(right.style, isNull);
    });

    testWidgets('le differenze hanno una croce e le giuste una spunta', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      Icon leadingOf(String key) {
        final tile = tester.widget<ListTile>(find.byKey(ValueKey(key)));
        return tile.leading! as Icon;
      }

      expect(leadingOf('review-edge-0').icon, Icons.check);
      expect(leadingOf('review-edge-1').icon, Icons.close);
      expect(leadingOf('review-edge-2').icon, Icons.close);
      expect(leadingOf('review-edge-3').icon, Icons.close);
      expect(leadingOf('review-corner-0').icon, Icons.close);
    });

    testWidgets('con tutto giusto lo dice', (tester) async {
      await show(tester, ReviewLettersView(letters: _exactLetters()));

      expect(find.text(AppStrings.reviewLettersAllRight), findsOneWidget);
    });

    testWidgets('con una differenza non lo dice', (tester) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      expect(find.text(AppStrings.reviewLettersAllRight), findsNothing);
    });

    testWidgets('con la parità sbagliata non lo dice, anche a lettere giuste', (
      tester,
    ) async {
      final letters = ReviewLetters(
        edges: [_match('A')],
        corners: [_match('B')],
        parityExpected: true,
        parityPerformed: 0,
      );

      await show(tester, ReviewLettersView(letters: letters));

      expect(find.text(AppStrings.reviewLettersAllRight), findsNothing);
    });

    testWidgets('senza lettere lo dice per spigoli e angoli', (tester) async {
      final letters = ReviewLetters(
        edges: const [],
        corners: const [],
        parityExpected: false,
        parityPerformed: 0,
      );

      await show(tester, ReviewLettersView(letters: letters));

      expect(find.text(AppStrings.reviewLettersNone), findsNWidgets(2));
    });
  });

  group('ReviewLettersView: parità', () {
    /// Il testo e l'icona della riga della parità.
    Future<(String, IconData)> parityRow(
      WidgetTester tester, {
      required bool expected,
      required int performed,
    }) async {
      await show(
        tester,
        ReviewLettersView(
          letters: _letters(
            parityExpected: expected,
            parityPerformed: performed,
          ),
        ),
      );
      final tile = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-parity')),
      );
      return ((tile.title! as Text).data!, (tile.leading! as Icon).icon!);
    }

    testWidgets('serviva ed è stata eseguita: giusta', (tester) async {
      final (text, icon) = await parityRow(
        tester,
        expected: true,
        performed: 1,
      );

      expect(text, 'Serviva ed è stata eseguita.');
      expect(icon, Icons.check);
    });

    testWidgets('serviva e non è stata eseguita: sbagliata', (tester) async {
      final (text, icon) = await parityRow(
        tester,
        expected: true,
        performed: 0,
      );

      expect(text, 'Serviva e non è stata eseguita.');
      expect(icon, Icons.close);
    });

    testWidgets('non serviva e non è stata eseguita: giusta', (tester) async {
      final (text, icon) = await parityRow(
        tester,
        expected: false,
        performed: 0,
      );

      expect(text, 'Non serviva e non è stata eseguita.');
      expect(icon, Icons.check);
    });

    testWidgets('non serviva ed è stata eseguita: sbagliata', (tester) async {
      final (text, icon) = await parityRow(
        tester,
        expected: false,
        performed: 1,
      );

      expect(text, 'Non serviva ed è stata eseguita.');
      expect(icon, Icons.close);
    });

    testWidgets('eseguita più volte dice quante', (tester) async {
      final (text, icon) = await parityRow(
        tester,
        expected: true,
        performed: 2,
      );

      expect(text, 'Serviva ed è stata eseguita 2 volte.');
      expect(icon, Icons.close);
    });
  });

  group('ReviewLettersView: sezioni', () {
    testWidgets('stanno in ordine: spigoli, parità, angoli', (tester) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      double top(String text) => tester.getTopLeft(find.text(text)).dy;

      expect(
        top(AppStrings.reviewLettersEdges),
        lessThan(top(AppStrings.reviewLettersParity)),
      );
      expect(
        top(AppStrings.reviewLettersParity),
        lessThan(top(AppStrings.reviewLettersCorners)),
      );
    });

    testWidgets('la parità sta dopo gli spigoli e prima degli angoli', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;

      expect(top('review-edge-3'), lessThan(top('review-parity')));
      expect(top('review-parity'), lessThan(top('review-corner-0')));
    });

    testWidgets('il titolo della parità è come quelli di spigoli e angoli', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      TextStyle? styleOf(String title) =>
          tester.widget<Text>(find.text(title)).style;

      expect(styleOf(AppStrings.reviewLettersParity), isNotNull);
      expect(
        styleOf(AppStrings.reviewLettersParity),
        styleOf(AppStrings.reviewLettersEdges),
      );
      expect(
        styleOf(AppStrings.reviewLettersParity),
        styleOf(AppStrings.reviewLettersCorners),
      );
    });

    testWidgets('la parità sbagliata è in evidenza, quella giusta no', (
      tester,
    ) async {
      await show(
        tester,
        ReviewLettersView(
          letters: _letters(parityExpected: true, parityPerformed: 0),
        ),
      );
      final colors = colorsOf(tester, ReviewLettersView);

      final wrong = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-parity')),
      );
      final text = wrong.title! as Text;

      expect(text.style?.color, colors.error);
      expect(text.style?.fontWeight, FontWeight.bold);

      await show(
        tester,
        ReviewLettersView(
          letters: _letters(parityExpected: true, parityPerformed: 1),
        ),
      );
      final right = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-parity')),
      );

      expect((right.title! as Text).style, isNull);
    });
  });

  group('ReviewLettersView: copia', () {
    late FakeClipboard clipboard;

    setUp(() {
      clipboard = FakeClipboard();
    });

    Future<void> showAndCopy(
      WidgetTester tester,
      ReviewLetters letters,
      String key,
    ) async {
      clipboard.install(tester);
      await show(tester, ReviewLettersView(letters: letters));
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }

    testWidgets('ogni sezione ha la sua icona di copia', (tester) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      expect(find.byKey(const ValueKey('review-edge-copy')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-copy-parity')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-corner-copy')), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsNWidgets(3));
    });

    testWidgets('gli spigoli si copiano con il loro titolo', (tester) async {
      await showAndCopy(tester, _letters(), 'review-edge-copy');

      expect(clipboard.copied, [
        'Spigoli\nA: giusta\nAttesa B, eseguita D\nAttesa C, non eseguita\n'
            'Eseguita E, non prevista',
      ]);
    });

    testWidgets('gli angoli si copiano con il loro titolo', (tester) async {
      await showAndCopy(tester, _letters(), 'review-corner-copy');

      expect(clipboard.copied, ['Angoli\nAttesa F, blocco non riconosciuto']);
    });

    testWidgets('la parità si copia con il suo titolo', (tester) async {
      await showAndCopy(
        tester,
        _letters(parityExpected: true, parityPerformed: 1),
        'review-copy-parity',
      );

      expect(clipboard.copied, ['Parità\nServiva ed è stata eseguita.']);
    });

    testWidgets('una sezione senza lettere si copia lo stesso', (tester) async {
      final letters = ReviewLetters(
        edges: const [],
        corners: const [],
        parityExpected: false,
        parityPerformed: 0,
      );

      await showAndCopy(tester, letters, 'review-corner-copy');

      expect(clipboard.copied, ['Angoli\nNessuna lettera']);
    });

    testWidgets('copiare non porta la riproduzione da nessuna parte', (
      tester,
    ) async {
      final shown = <int>[];
      clipboard.install(tester);
      await show(
        tester,
        ReviewLettersView(letters: _letters(), onShow: shown.add),
      );

      await tester.tap(find.byKey(const ValueKey('review-edge-copy')));
      await tester.pump();

      expect(shown, isEmpty);
    });
  });

  group('ReviewLettersView: tocchi', () {
    testWidgets('una lettera con il suo blocco porta la riproduzione lì', (
      tester,
    ) async {
      final shown = <int>[];
      await show(
        tester,
        ReviewLettersView(letters: _letters(), onShow: shown.add),
      );

      await tester.tap(find.text('Attesa B, eseguita D'));
      await tester.tap(find.text('Eseguita E, non prevista'));
      await tester.tap(find.text('A: giusta'));

      expect(shown, [6, 12, 0]);
    });

    testWidgets('una lettera senza blocco non si può toccare', (tester) async {
      await show(
        tester,
        ReviewLettersView(letters: _letters(), onShow: (_) {}),
      );

      final missing = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-edge-2')),
      );
      final unrecognized = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-corner-0')),
      );

      expect(missing.onTap, isNull);
      expect(unrecognized.onTap, isNull);
    });

    testWidgets('la parità eseguita porta la riproduzione al suo blocco', (
      tester,
    ) async {
      final shown = <int>[];
      await show(
        tester,
        ReviewLettersView(
          letters: _letters(
            parityExpected: true,
            parityPerformed: 1,
            parityFirstMove: 20,
          ),
          onShow: shown.add,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('review-parity')));

      expect(shown, [20]);
    });

    testWidgets('la parità non eseguita non si può toccare', (tester) async {
      await show(
        tester,
        ReviewLettersView(
          letters: _letters(parityExpected: true),
          onShow: (_) {},
        ),
      );

      final tile = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-parity')),
      );

      expect(tile.onTap, isNull);
    });

    testWidgets('senza chi ascolta nessuna lettera si può toccare', (
      tester,
    ) async {
      await show(tester, ReviewLettersView(letters: _letters()));

      final tile = tester.widget<ListTile>(
        find.byKey(const ValueKey('review-edge-1')),
      );

      expect(tile.onTap, isNull);
    });
  });

  group('ReviewDiagnosisView: successo e +2', () {
    testWidgets('un successo dice che non ci sono errori', (tester) async {
      await show(tester, ReviewDiagnosisView(review: _review(Outcome.success)));

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewSuccessNoErrors), findsOneWidget);
    });

    testWidgets('un +2 con una mossa in più lo dice', (tester) async {
      final review = _review(
        Outcome.plusTwo,
        plusTwo: const PlusTwoEvidence(
          kind: PlusTwoKind.extraMoves,
          firstMove: 5,
          endMove: 6,
          correction: Move(Face.up, Turn.counterclockwise),
          userCorrection: FaceMove(Face.up, Turn.counterclockwise),
        ),
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(
        find.text(
          "Il cubo era risolto prima dell'ultima mossa: senza la mossa "
          'evidenziata sarebbe un successo.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('un +2 con più mosse in più dice quante', (tester) async {
      final review = _review(
        Outcome.plusTwo,
        plusTwo: const PlusTwoEvidence(
          kind: PlusTwoKind.extraMoves,
          firstMove: 4,
          endMove: 6,
          correction: Move(Face.up, Turn.counterclockwise),
          userCorrection: FaceMove(Face.up, Turn.counterclockwise),
        ),
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(
        find.textContaining('risolto 2 mosse prima della fine'),
        findsOneWidget,
      );
    });

    testWidgets("un +2 con la mossa che manca la scrive come l'utente", (
      tester,
    ) async {
      final review = _review(
        Outcome.plusTwo,
        plusTwo: const PlusTwoEvidence(
          kind: PlusTwoKind.missingMove,
          firstMove: 6,
          endMove: 6,
          correction: Move(Face.up, Turn.counterclockwise),
          userCorrection: FaceMove(Face.up, Turn.counterclockwise),
        ),
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.textContaining("eseguendo U' dopo"), findsOneWidget);
    });

    testWidgets('un +2 senza la prova non mostra niente', (tester) async {
      await show(tester, ReviewDiagnosisView(review: _review(Outcome.plusTwo)));

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsNothing);
    });
  });

  group('ReviewDiagnosisView: spazio sotto il titolo', () {
    const headerKey = ValueKey('diagnosis-header');
    const header = SizedBox(key: headerKey, height: 20, child: Text('Causa'));

    ErrorHypothesis recall() => ErrorHypothesis(
      ErrorCause.recall,
      ErrorPoint(
        kind: BlockKind.edge,
        firstMove: 2,
        endMove: 5,
        letterIndex: 1,
        expected: const ['B'],
        observed: const ['D'],
      ),
    );

    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    testWidgets('sta subito sotto il titolo e prima delle cause', (
      tester,
    ) async {
      final review = _review(Outcome.dnf, hypotheses: [recall()]);

      await show(tester, ReviewDiagnosisView(review: review, header: header));

      final title = find.text(AppStrings.reviewDiagnosisTitle);
      final hint = find.text(AppStrings.reviewHypothesesHint);
      final card = find.byKey(const ValueKey('review-error-0-cause-0'));
      expect(top(tester, title), lessThan(top(tester, find.byKey(headerKey))));
      expect(top(tester, find.byKey(headerKey)), lessThan(top(tester, hint)));
      expect(top(tester, hint), lessThan(top(tester, card)));
    });

    testWidgets('con un successo sta tra il titolo e la riga che lo dice', (
      tester,
    ) async {
      await show(
        tester,
        ReviewDiagnosisView(review: _review(Outcome.success), header: header),
      );

      final title = find.text(AppStrings.reviewDiagnosisTitle);
      final success = find.text(AppStrings.reviewSuccessNoErrors);
      expect(top(tester, title), lessThan(top(tester, find.byKey(headerKey))));
      expect(
        top(tester, find.byKey(headerKey)),
        lessThan(top(tester, success)),
      );
    });

    testWidgets('con lo spazio anche senza cause si vede il titolo', (
      tester,
    ) async {
      await show(
        tester,
        ReviewDiagnosisView(review: _review(Outcome.plusTwo), header: header),
      );

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsOneWidget);
      expect(find.byKey(headerKey), findsOneWidget);
    });

    testWidgets("senza lo spazio non c'è niente in più", (tester) async {
      final review = _review(Outcome.dnf, hypotheses: [recall()]);

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.byKey(headerKey), findsNothing);
      expect(find.text(AppStrings.reviewHypothesesHint), findsOneWidget);
    });
  });

  group('ReviewDiagnosisView: DNF', () {
    ErrorHypothesis recall() => ErrorHypothesis(
      ErrorCause.recall,
      ErrorPoint(
        kind: BlockKind.edge,
        firstMove: 2,
        endMove: 5,
        letterIndex: 1,
        expected: const ['B'],
        observed: const ['D'],
      ),
    );

    ErrorHypothesis forgottenParity() => ErrorHypothesis(
      ErrorCause.parityError,
      ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 8,
        endMove: 8,
        parityFault: ParityFault.forgotten,
      ),
    );

    ErrorHypothesis untyped() => ErrorHypothesis(
      ErrorCause.setupExecution,
      ErrorPoint(kind: null, firstMove: 0, endMove: 4),
    );

    testWidgets('mostra la spiegazione e una scheda per ogni causa', (
      tester,
    ) async {
      final review = _review(
        Outcome.dnf,
        hypotheses: [recall(), forgottenParity(), untyped()],
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewHypothesesHint), findsOneWidget);
      for (var index = 0; index < 3; index++) {
        expect(find.byKey(ValueKey('review-error-$index')), findsOneWidget);
        expect(
          find.byKey(ValueKey('review-error-$index-cause-0')),
          findsOneWidget,
        );
      }
      expect(find.text('Richiamo'), findsOneWidget);
      expect(find.text('Parità'), findsOneWidget);
      expect(find.text('Esecuzione del setup'), findsOneWidget);
    });

    testWidgets("di ogni causa dice che cos'è e dove si verifica", (
      tester,
    ) async {
      final review = _review(Outcome.dnf, hypotheses: [recall()]);

      await show(tester, ReviewDiagnosisView(review: review));

      expect(
        find.textContaining(AppStrings.reviewCauseHint(ErrorCause.recall)),
        findsOneWidget,
      );
      expect(
        find.textContaining('Spigoli, lettera 2 (attesa B, eseguita D)'),
        findsOneWidget,
      );
      expect(find.textContaining('mosse 3-5'), findsOneWidget);
    });

    testWidgets('un tratto senza tipo si dice non riconosciuto, con le mosse', (
      tester,
    ) async {
      final review = _review(Outcome.dnf, hypotheses: [untyped()]);

      await show(tester, ReviewDiagnosisView(review: review));

      expect(
        find.textContaining('Tratto di mosse non riconosciuto, mosse 1-4'),
        findsOneWidget,
      );
    });

    testWidgets('la parità dimenticata non ha mosse da indicare', (
      tester,
    ) async {
      final review = _review(Outcome.dnf, hypotheses: [forgottenParity()]);

      await show(tester, ReviewDiagnosisView(review: review, onShow: (_) {}));

      expect(
        find.textContaining('Algoritmo di parità non eseguito'),
        findsOneWidget,
      );
      expect(find.textContaining('mossa'), findsNothing);
      final card = tester.widget<ListTile>(
        find.descendant(
          of: find.byKey(const ValueKey('review-error-0-cause-0')),
          matching: find.byType(ListTile),
        ),
      );
      expect(card.onTap, isNull);
    });

    testWidgets('toccare una causa con delle mosse porta la riproduzione', (
      tester,
    ) async {
      final shown = <int>[];
      final review = _review(Outcome.dnf, hypotheses: [recall(), untyped()]);
      await show(
        tester,
        ReviewDiagnosisView(review: review, onShow: shown.add),
      );

      await tester.tap(find.text('Richiamo'));
      await tester.tap(find.text('Esecuzione del setup'));

      expect(shown, [2, 0]);
    });

    testWidgets('senza chi ascolta nessuna causa si può toccare', (
      tester,
    ) async {
      final review = _review(Outcome.dnf, hypotheses: [recall()]);

      await show(tester, ReviewDiagnosisView(review: review));

      final tile = tester.widget<ListTile>(
        find.descendant(
          of: find.byKey(const ValueKey('review-error-0-cause-0')),
          matching: find.byType(ListTile),
        ),
      );
      expect(tile.onTap, isNull);
    });

    testWidgets("se nessuna causa spiega l'errore lo dice", (tester) async {
      final review = _review(Outcome.dnf, isExplained: false);

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewUnexplained), findsOneWidget);
      expect(find.text(AppStrings.reviewHypothesesHint), findsNothing);
    });

    testWidgets('senza cause e senza analisi non mostra niente', (
      tester,
    ) async {
      await show(tester, ReviewDiagnosisView(review: _review(Outcome.dnf)));

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsNothing);
    });
  });

  group('ReviewDiagnosisView: errori raggruppati', () {
    ErrorPoint letterPoint({int firstMove = 2, int endMove = 5}) => ErrorPoint(
      kind: BlockKind.edge,
      firstMove: firstMove,
      endMove: endMove,
      letterIndex: 1,
      expected: const ['B'],
      observed: const ['D'],
    );

    /// Le tre cause di una lettera sbagliata, nello stesso punto.
    List<ErrorHypothesis> wrongLetter(ErrorPoint point) => [
      ErrorHypothesis(ErrorCause.memo, point),
      ErrorHypothesis(ErrorCause.recall, point),
      ErrorHypothesis(ErrorCause.wrongSetup, point),
    ];

    List<ReviewMove> movesOf(List<String> notations) => [
      for (var index = 0; index < notations.length; index++)
        ReviewMove(
          index: index,
          notation: notations[index],
          elapsed: Duration(milliseconds: 100 * index),
        ),
    ];

    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    testWidgets('le cause dello stesso punto stanno sotto un errore solo', (
      tester,
    ) async {
      final review = _review(
        Outcome.dnf,
        hypotheses: wrongLetter(letterPoint()),
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.byKey(const ValueKey('review-error-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-error-1')), findsNothing);
      expect(
        find.text(
          'Errore 1: Spigoli, lettera 2 (attesa B, eseguita D), mosse 3-5',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('lettera 2'), findsOneWidget);
      for (var index = 0; index < 3; index++) {
        expect(
          find.byKey(ValueKey('review-error-0-cause-$index')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const ValueKey('review-error-0-cause-3')),
        findsNothing,
      );
      expect(find.text('Memorizzazione'), findsOneWidget);
      expect(find.text('Richiamo'), findsOneWidget);
      expect(find.text('Setup sbagliato'), findsOneWidget);
    });

    testWidgets("gli errori sono numerati nell'ordine della solve", (
      tester,
    ) async {
      final review = _review(
        Outcome.dnf,
        hypotheses: [
          ...wrongLetter(letterPoint()),
          ErrorHypothesis(
            ErrorCause.recall,
            letterPoint(firstMove: 8, endMove: 9),
          ),
        ],
      );

      await show(tester, ReviewDiagnosisView(review: review));

      expect(find.textContaining('Errore 1: '), findsOneWidget);
      expect(
        find.text(
          'Errore 2: Spigoli, lettera 2 (attesa B, eseguita D), mossa 9',
        ),
        findsOneWidget,
      );
      expect(
        top(tester, find.byKey(const ValueKey('review-error-0'))),
        lessThan(top(tester, find.byKey(const ValueKey('review-error-1')))),
      );
      expect(
        find.byKey(const ValueKey('review-error-1-cause-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('review-error-1-cause-1')),
        findsNothing,
      );
    });

    testWidgets("le mosse eseguite nel tratto stanno sotto l'intestazione", (
      tester,
    ) async {
      final review = _review(
        Outcome.dnf,
        moves: movesOf(['R', 'U', 'U', "U'", "R'", 'F']),
        hypotheses: [
          ErrorHypothesis(
            ErrorCause.recall,
            letterPoint(firstMove: 1, endMove: 4),
          ),
        ],
      );

      await show(tester, ReviewDiagnosisView(review: review));

      final heading = find.byKey(const ValueKey('review-error-0'));
      final moves = find.byKey(const ValueKey('review-error-moves-0'));
      final cause = find.byKey(const ValueKey('review-error-0-cause-0'));
      expect(tester.widget<Text>(moves).data, "Mosse eseguite: U2 U'");
      expect(top(tester, heading), lessThan(top(tester, moves)));
      expect(top(tester, moves), lessThan(top(tester, cause)));
    });

    testWidgets('un errore senza mosse non ha la riga delle mosse', (
      tester,
    ) async {
      final shown = <int>[];
      final review = _review(
        Outcome.dnf,
        moves: movesOf(['R', 'U']),
        hypotheses: [
          ErrorHypothesis(
            ErrorCause.parityError,
            ErrorPoint(
              kind: BlockKind.parity,
              firstMove: 2,
              endMove: 2,
              parityFault: ParityFault.forgotten,
            ),
          ),
        ],
      );

      await show(
        tester,
        ReviewDiagnosisView(review: review, onShow: shown.add),
      );
      await tester.tap(find.byKey(const ValueKey('review-error-0')));

      expect(
        find.text('Errore 1: Algoritmo di parità non eseguito'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('review-error-moves-0')), findsNothing);
      expect(shown, isEmpty);
    });

    testWidgets("toccare l'intestazione o una causa porta alla prima mossa", (
      tester,
    ) async {
      final shown = <int>[];
      final review = _review(
        Outcome.dnf,
        hypotheses: wrongLetter(letterPoint()),
      );
      await show(
        tester,
        ReviewDiagnosisView(review: review, onShow: shown.add),
      );

      await tester.tap(find.byKey(const ValueKey('review-error-0')));
      await tester.tap(find.byKey(const ValueKey('review-error-0-cause-1')));

      expect(shown, [2, 2]);
    });
  });
}
