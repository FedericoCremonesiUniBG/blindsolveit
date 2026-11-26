import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_editor.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_setup_moves_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

// Le repliche delle trentaquattro zone della panoramica (card #77): ognuna si
// costruisce da sola, con gli stessi testi delle schermate vere e i dati
// d'esempio, e i suoi pulsanti sono accesi anche se non si possono toccare.

/// Il pacchetto delle associazioni d'esempio, come lo chiede la conferma.
final _associationsPackage = AssociationsPackage(OverviewExample.associations);

/// I testi di una voce dello storico, come li mostra la sua scheda.
List<String> _historyTexts(ExampleSolve solve) {
  final official = solve.official;
  return [
    AppStrings.historyTitle(
      solve.outcome,
      official == null ? null : formatAttemptTime(official),
    ),
    formatSavedAt(solve.savedAt),
    AppStrings.historyTimes(
      formatAttemptTime(solve.memo),
      formatAttemptTime(solve.execution),
      formatAttemptTime(solve.total),
    ),
    if (solve.causes.isNotEmpty) AppStrings.historyCauses(solve.causes),
    if (solve.note.isNotEmpty) solve.note,
  ];
}

/// I testi dei tempi del risultato di una solve.
List<String> _timeTexts(ExampleSolve solve) => [
  AppStrings.attemptTimeMemo,
  AppStrings.attemptTimeExecution,
  AppStrings.attemptTimeTotal,
  formatAttemptTime(solve.memo),
  formatAttemptTime(solve.execution),
  formatAttemptTime(solve.total),
];

/// I testi che ogni replica deve mostrare, per zona. Le zone che sono fatte
/// solo da un componente (il cubo, i tasti di rotazione) non ne hanno.
final _texts = <OverviewZone, List<String>>{
  OverviewZone.homeConnection: [
    AppStrings.connectionConnected(OverviewExample.cubeName),
    AppStrings.connectionBattery(OverviewExample.battery),
  ],
  OverviewZone.homeSections: [
    for (final section in AppSections.all) ...[
      section.title,
      section.description,
    ],
  ],
  OverviewZone.connectionSearch: [
    AppStrings.connectionInstructions,
    AppStrings.connectionSearching,
    OverviewExample.cubeName,
    OverviewExample.otherCubeName,
    AppStrings.connectionStopSearch,
  ],
  OverviewZone.connectionStatus: [
    AppStrings.connectionConnected(OverviewExample.cubeName),
    AppStrings.connectionBattery(OverviewExample.battery),
    AppStrings.connectionDisconnect,
  ],
  OverviewZone.connectionConfirm: [
    AppStrings.connectionAskMatch,
    AppStrings.connectionMatchYes,
    AppStrings.connectionMatchNo,
  ],
  OverviewZone.cubeBluetooth: [AppStrings.sectionCube],
  OverviewZone.cubeView: [],
  OverviewZone.cubeRotation: [],
  OverviewZone.attemptOrientation: [
    AppStrings.attemptIdleHint,
    AppStrings.attemptOrientationLabel,
    AppStrings.orientationWheelTop,
    AppStrings.orientationWheelFront,
    'Bianco in alto, verde davanti',
  ],
  OverviewZone.attemptStart: [AppStrings.attemptStart],
  OverviewZone.attemptScramble: [
    AppStrings.attemptScrambleHint,
    for (final step in OverviewExample.scrambleSteps) step.notation,
  ],
  OverviewZone.attemptMemoExecution: [
    AppStrings.attemptMemo,
    formatAttemptTime(OverviewExample.timer, decimals: 1),
    AppStrings.attemptFinishHint,
    AppStrings.viewRotationTitle,
  ],
  OverviewZone.attemptResult: [
    AppStrings.outcomeLabel(Outcome.success),
    AppStrings.attemptTimeOfficial,
    ..._timeTexts(OverviewExample.successSolve),
    AppStrings.attemptSaved,
    AppStrings.attemptReview,
  ],
  OverviewZone.historyList: [
    ..._historyTexts(OverviewExample.successSolve),
    ..._historyTexts(OverviewExample.plusTwoSolve),
  ],
  OverviewZone.historyEntry: _historyTexts(OverviewExample.dnfSolve),
  OverviewZone.historyOpen: _historyTexts(OverviewExample.successSolve),
  OverviewZone.reviewHeader: [
    AppStrings.outcomeLabel(Outcome.dnf),
    AppStrings.reviewSavedAt(formatSavedAt(OverviewExample.dnfSolve.savedAt)),
    ..._timeTexts(OverviewExample.dnfSolve),
    AppStrings.reviewCopyAll,
    AppStrings.deleteAttemptButton,
  ],
  OverviewZone.reviewReplay: [
    AppStrings.reviewReplayTitle,
    AppStrings.reviewPosition(
      OverviewExample.replayPosition,
      OverviewExample.replayLength,
    ),
    AppStrings.reviewSpeedTitle,
    AppStrings.viewRotationTitle,
  ],
  OverviewZone.reviewSections: [
    AppStrings.reviewSetupMovesTitle,
    AppStrings.reviewSetupMovesAttempt,
    AppStrings.reviewSetupMovesCurrent,
    AppStrings.reviewSetupMovesAttemptHint,
    AppStrings.reviewMovesTitle,
    AppStrings.reviewMovesHint,
    AppStrings.reviewBlockEdge(OverviewExample.edgeBlockLetter),
    AppStrings.reviewPartSetup,
    AppStrings.reviewPartAlgorithm,
    AppStrings.reviewPartUndo,
  ],
  OverviewZone.reviewNote: [
    AppStrings.reviewNoteCauseLabel,
    AppStrings.reviewNoteCausesHint,
    for (final cause in ErrorCause.values) AppStrings.reviewCause(cause),
    AppStrings.reviewNoteTitle,
    AppStrings.reviewNoteLabel,
    OverviewExample.dnfSolve.note,
    AppStrings.reviewNoteSave,
  ],
  OverviewZone.transcriptionOrientation: [
    AppStrings.transcriptionIdleHint,
    AppStrings.transcriptionOrientationLabel,
    AppStrings.orientationWheelTop,
    AppStrings.orientationWheelFront,
    'Bianco in alto, verde davanti',
  ],
  OverviewZone.transcriptionStart: [AppStrings.transcriptionStart],
  OverviewZone.transcriptionMoves: [
    AppStrings.transcriptionFinished,
    AppStrings.transcriptionMoveCount(OverviewExample.transcriptionMoves),
    OverviewExample.transcription,
  ],
  OverviewZone.transcriptionRewrite: [
    AppStrings.transcriptionRewriteHint,
    AppStrings.transcriptionRewrite,
    AppStrings.transcriptionRewriteAccepted,
    AppStrings.transcriptionNew,
  ],
  OverviewZone.algorithmsList: [
    AppStrings.setupMovesIntro,
    for (final category in ExerciseCategory.values)
      AppStrings.setupMovesSection(category),
    // Si vedono le voci della sezione scelta, gli spigoli.
    for (final (entry, notation) in OverviewExample.setupRows)
      if (SetupMovesViewState.sectionOf(entry.kind) ==
          ExerciseCategory.edges) ...[
        AppStrings.setupMovesEntryLabel(entry),
        notation,
      ],
  ],
  OverviewZone.algorithmsEdit: [
    AppStrings.setupMovesEditHint,
    AppStrings.setupMovesDefaultLine(OverviewExample.editedMoves),
    AppStrings.setupMovesEmptyNotAllowed,
    AppStrings.setupMovesUseDefault,
    AppStrings.setupMovesWriteWithCube,
    AppStrings.setupMovesSave,
  ],
  OverviewZone.algorithmsExercise: [
    AppStrings.setupExerciseOpen,
    AppStrings.setupExerciseChoicePrompt,
    for (final category in ExerciseCategory.values) ...[
      AppStrings.setupExerciseCategory(category),
      AppStrings.setupExerciseCategoryHint(category),
    ],
  ],
  OverviewZone.associationsLetters: [
    AppStrings.associationsCount(
      OverviewExample.associations.filledCount,
      LetterPair.count,
    ),
    AppStrings.associationsFirst,
    AppStrings.associationsSecond,
    AppStrings.associationsDeselect,
    OverviewExample.pairFirst,
    OverviewExample.pairSecond,
  ],
  OverviewZone.associationsWord: [
    AppStrings.associationsPair(
      LetterPair(OverviewExample.pairFirst, OverviewExample.pairSecond),
    ),
    AppStrings.associationsWordLabel,
    AppStrings.associationsWordHint,
    OverviewExample.pairWord,
    AppStrings.associationsSave,
  ],
  OverviewZone.associationsTable: [
    AppStrings.associationsTable,
    AppStrings.associationsTableHint,
    ...OverviewExample.tableLetters,
    for (final row in OverviewExample.tableWords) ...row.whereType<String>(),
  ],
  OverviewZone.associationsExercise: [
    AppStrings.associationsExerciseSection,
    AppStrings.associationsExerciseSectionHint,
    AppStrings.associationsExerciseOpen,
  ],
  OverviewZone.dataCategories: [
    AppStrings.dataIntro,
    AppStrings.dataExport,
    AppStrings.dataImport,
    for (final category in DataCategory.values) ...[
      AppStrings.dataCategoryName(category),
      AppStrings.dataCategoryHint(category),
    ],
  ],
  OverviewZone.dataExport: [AppStrings.dataExport, AppStrings.dataExported],
  OverviewZone.dataImport: [
    AppStrings.dataImport,
    AppStrings.dataConfirmTitle(_associationsPackage.category),
    AppStrings.dataConfirmBody(_associationsPackage),
    AppStrings.dataConfirmCancel,
    AppStrings.dataConfirmReplace,
  ],
};

/// Se [after] viene dopo [before] nell'ordine di lettura: più in basso, o sulla
/// stessa riga più a destra. I pulsanti delle sezioni vanno a capo se lo
/// schermo è stretto (e nei test il carattere è molto largo).
bool _readsAfter(Offset after, Offset before) =>
    after.dy > before.dy || (after.dy == before.dy && after.dx > before.dx);

void main() {
  /// Costruisce la replica della [zone], da sola, su uno schermo molto alto.
  Future<void> show(WidgetTester tester, OverviewZone zone) async {
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: overviewZoneReplica(zone)),
        ),
      ),
    );
  }

  group('overviewZoneReplica: testi', () {
    test('ogni zona ha i suoi testi da controllare', () {
      expect(_texts.keys.toSet(), OverviewZone.values.toSet());
    });

    for (final zone in OverviewZone.values) {
      testWidgets("${zone.name}: si costruisce con i testi dell'app", (
        tester,
      ) async {
        await show(tester, zone);

        expect(tester.takeException(), isNull);
        for (final text in _texts[zone]!) {
          expect(find.text(text), findsWidgets, reason: text);
        }
      });
    }
  });

  group('overviewZoneReplica: componenti veri', () {
    testWidgets('la barra del cubo ha il pulsante del Bluetooth', (
      tester,
    ) async {
      await show(tester, OverviewZone.cubeBluetooth);

      expect(find.byIcon(Icons.bluetooth), findsOneWidget);
      expect(find.byTooltip(AppStrings.connectionOpen), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    });

    testWidgets("l'elenco ha i tre pulsanti delle sezioni, in ordine", (
      tester,
    ) async {
      await show(tester, OverviewZone.algorithmsList);

      expect(find.byType(SetupMovesSectionSelector), findsOneWidget);
      final corners = [
        for (final category in ExerciseCategory.values)
          tester.getTopLeft(find.byKey(setupMovesSectionKey(category))),
      ];
      expect(corners.toSet(), hasLength(3));
      for (var i = 1; i < corners.length; i++) {
        expect(
          _readsAfter(corners[i], corners[i - 1]),
          isTrue,
          reason: '${ExerciseCategory.values[i]}',
        );
      }
    });

    testWidgets("l'elenco ha scelti gli spigoli e ne mostra solo le voci", (
      tester,
    ) async {
      await show(tester, OverviewZone.algorithmsList);

      bool selected(ExerciseCategory category) => tester
          .widget<ChoiceChip>(find.byKey(setupMovesSectionKey(category)))
          .selected;
      expect(selected(ExerciseCategory.edges), isTrue);
      expect(selected(ExerciseCategory.corners), isFalse);
      expect(selected(ExerciseCategory.algorithms), isFalse);
      for (final (entry, notation) in OverviewExample.setupRows) {
        final shown =
            SetupMovesViewState.sectionOf(entry.kind) == ExerciseCategory.edges;
        final label = find.text(AppStrings.setupMovesEntryLabel(entry));
        expect(label, shown ? findsOneWidget : findsNothing, reason: '$entry');
        expect(
          find.text(notation),
          shown ? findsOneWidget : findsNothing,
          reason: '$entry',
        );
      }
    });

    testWidgets('la nota ha le vere caselle con le cause del DNF scelte', (
      tester,
    ) async {
      await show(tester, OverviewZone.reviewNote);

      final chips = tester.widget<ReviewCauseChips>(
        find.byType(ReviewCauseChips),
      );
      expect(chips.chosen, OverviewExample.dnfSolve.causes);
      expect(chips.chosen, hasLength(greaterThan(1)));
      expect(find.byType(FilterChip), findsNWidgets(ErrorCause.values.length));
    });

    testWidgets('la scelta del tentativo ha le vere rotelle sullo standard', (
      tester,
    ) async {
      await show(tester, OverviewZone.attemptOrientation);

      expect(find.byType(OrientationWheels), findsOneWidget);
      expect(
        tester.widget<FaceWheel>(find.byKey(orientationTopWheelKey)).selected,
        Face.up,
      );
      expect(
        tester.widget<FaceWheel>(find.byKey(orientationFrontWheelKey)).selected,
        Face.front,
      );
    });

    testWidgets('la trascrizione ha le vere rotelle sullo standard', (
      tester,
    ) async {
      await show(tester, OverviewZone.transcriptionOrientation);

      expect(find.byType(OrientationWheels), findsOneWidget);
      expect(
        tester.widget<FaceWheel>(find.byKey(orientationTopWheelKey)).selected,
        Face.up,
      );
      expect(
        tester.widget<FaceWheel>(find.byKey(orientationFrontWheelKey)).selected,
        Face.front,
      );
    });

    testWidgets('la vista del cubo mostra il cubo in 3D', (tester) async {
      await show(tester, OverviewZone.cubeView);

      expect(find.byType(Cube3DRendererView), findsOneWidget);
    });

    testWidgets('la rotazione ha i tasti veri della vista', (tester) async {
      await show(tester, OverviewZone.cubeRotation);

      expect(find.byType(ViewRotationControls), findsOneWidget);
    });

    testWidgets('la domanda sul cubo ha lo sviluppo piatto', (tester) async {
      await show(tester, OverviewZone.connectionConfirm);

      expect(find.byType(FlatNetView), findsOneWidget);
    });

    testWidgets('la riscrittura e la modifica hanno la tastiera vera', (
      tester,
    ) async {
      await show(tester, OverviewZone.transcriptionRewrite);

      expect(find.byType(NotationInput), findsOneWidget);

      await show(tester, OverviewZone.algorithmsEdit);

      expect(find.byType(NotationInput), findsOneWidget);
    });

    testWidgets('il cronometro e la riproduzione hanno un cubo in 3D', (
      tester,
    ) async {
      await show(tester, OverviewZone.attemptMemoExecution);

      expect(find.byType(Cube3DRendererView), findsOneWidget);

      await show(tester, OverviewZone.reviewReplay);

      expect(find.byType(Cube3DRendererView), findsOneWidget);
    });

    testWidgets('il cronometro e la riproduzione hanno i tasti della vista', (
      tester,
    ) async {
      await show(tester, OverviewZone.attemptMemoExecution);

      expect(find.byType(ViewRotationControls), findsOneWidget);
      expect(find.text(AppStrings.viewReset), findsOneWidget);

      await show(tester, OverviewZone.reviewReplay);

      expect(find.byType(ViewRotationControls), findsOneWidget);
      expect(find.text(AppStrings.viewReset), findsOneWidget);
    });

    testWidgets('i tasti della vista stanno sotto il cubo che girano', (
      tester,
    ) async {
      for (final zone in [
        OverviewZone.attemptMemoExecution,
        OverviewZone.reviewReplay,
      ]) {
        await show(tester, zone);

        final cube = tester.getBottomLeft(find.byType(Cube3DRendererView));
        final controls = tester.getTopLeft(find.byType(ViewRotationControls));
        expect(controls.dy, greaterThan(cube.dy), reason: zone.name);
      }
    });

    testWidgets('la revisione ha la scelta delle setup moves sopra le viste', (
      tester,
    ) async {
      await show(tester, OverviewZone.reviewSections);

      final choice = find.byType(ReviewSetupMovesSelector);
      final sections = find.byType(ReviewSectionSelector);
      expect(choice, findsOneWidget);
      expect(sections, findsOneWidget);
      expect(
        tester.getBottomLeft(choice).dy,
        lessThanOrEqualTo(tester.getTopLeft(sections).dy),
      );
    });

    testWidgets('la scelta delle setup moves ha quelle del tentativo', (
      tester,
    ) async {
      await show(tester, OverviewZone.reviewSections);

      SegmentedButton<ReviewSetupMoves> choice() =>
          tester.widget<SegmentedButton<ReviewSetupMoves>>(
            find.byKey(const ValueKey('review-setup-moves')),
          );
      expect(choice().selected, {ReviewSetupMoves.attempt});

      await tester.tap(find.text(AppStrings.reviewSetupMovesCurrent));
      await tester.pump();

      // La replica non si muove: resta la scelta d'esempio.
      expect(choice().selected, {ReviewSetupMoves.attempt});
    });
  });

  group('overviewZoneReplica: dati d\'esempio', () {
    testWidgets('la revisione del DNF non ha il tempo ufficiale', (
      tester,
    ) async {
      await show(tester, OverviewZone.reviewHeader);

      expect(find.text(AppStrings.attemptTimeOfficial), findsNothing);
    });

    testWidgets('la voce aperta dello storico è accesa, le altre no', (
      tester,
    ) async {
      bool isSelected() =>
          tester.widget<ListTile>(find.byType(ListTile)).selected;

      await show(tester, OverviewZone.historyOpen);

      expect(isSelected(), isTrue);

      await show(tester, OverviewZone.historyEntry);

      expect(isSelected(), isFalse);
    });

    testWidgets("l'elenco dello storico ha due voci", (tester) async {
      await show(tester, OverviewZone.historyList);

      expect(find.byType(ListTile), findsNWidgets(2));
    });

    testWidgets('la tabella ha cinque righe, con le lettere in testa', (
      tester,
    ) async {
      await show(tester, OverviewZone.associationsTable);

      expect(find.byType(Table), findsOneWidget);
      expect(tester.widget<Table>(find.byType(Table)).children, hasLength(5));
    });

    testWidgets('le lettere scelte sono selezionate, le altre no', (
      tester,
    ) async {
      bool isSelected(String letter) => tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, letter))
          .selected;

      await show(tester, OverviewZone.associationsLetters);

      expect(isSelected(OverviewExample.pairFirst), isTrue);
      expect(isSelected(OverviewExample.pairSecond), isTrue);
      expect(isSelected('V'), isFalse);
      expect(isSelected('G'), isFalse);
    });

    testWidgets('le facce delle lettere sono spente: una sola è scelta', (
      tester,
    ) async {
      await show(tester, OverviewZone.associationsLetters);

      for (final face in LetterFace.values) {
        final label = AppStrings.associationsFaceLabel(face);
        final chips = tester.widgetList<ChoiceChip>(
          find.widgetWithText(ChoiceChip, label),
        );

        expect(chips, hasLength(2), reason: label);
        for (final chip in chips) {
          expect(chip.onSelected, isNull, reason: label);
        }
      }
    });

    testWidgets("l'importazione chiede conferma con le undici coppie", (
      tester,
    ) async {
      await show(tester, OverviewZone.dataImport);

      expect(find.text(AppStrings.dataConfirmReplace), findsOneWidget);
      expect(find.textContaining('(11)'), findsOneWidget);
    });
  });

  group('overviewZoneReplica: pulsanti', () {
    /// I pulsanti dentro i componenti [of]: sono quelli veri, che si spengono
    /// da soli (un tasto della notazione che sarebbe sbagliato, il ripristino
    /// della vista quando non è girata), e non quelli della replica.
    Set<ButtonStyleButton> buttonsIn(WidgetTester tester, Finder of) => tester
        .widgetList<ButtonStyleButton>(
          find.descendant(
            of: of,
            matching: find.byWidgetPredicate(
              (widget) => widget is ButtonStyleButton,
            ),
          ),
        )
        .toSet();

    for (final zone in OverviewZone.values) {
      testWidgets('${zone.name}: i pulsanti sono accesi', (tester) async {
        await show(tester, zone);

        final all = tester
            .widgetList<ButtonStyleButton>(
              find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
            )
            .toSet();
        final own = all
            .difference(buttonsIn(tester, find.byType(NotationInput)))
            .difference(buttonsIn(tester, find.byType(ViewRotationControls)));

        for (final button in own) {
          expect(button.onPressed, isNotNull);
        }
      });
    }
  });
}
