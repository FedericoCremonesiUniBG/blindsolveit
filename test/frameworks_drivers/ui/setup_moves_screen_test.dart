import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_edit_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_section_selector.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _edgeD = SetupMovesEntry.edgeSetup('D');
const _cornerV = SetupMovesEntry.cornerSetup('V');
const _saveKey = ValueKey('setup-edit-save');
const _clearKey = ValueKey('notation-clear');

/// Se [after] viene dopo [before] nell'ordine di lettura: più in basso, o sulla
/// stessa riga più a destra. I pulsanti delle sezioni vanno a capo se lo
/// schermo è stretto (e nei test il carattere è molto largo).
bool _readsAfter(Offset after, Offset before) =>
    after.dy > before.dy || (after.dy == before.dy && after.dx > before.dx);

void main() {
  late FakeUserDataRepository repository;
  late FakeCubeConnection connection;
  late SetupMovesPreference preference;

  setUp(() {
    repository = FakeUserDataRepository();
    connection = FakeCubeConnection();
    preference = SetupMovesPreference();
  });

  /// La sezione (o [home]) con il deposito finto e il cubo finto, su uno
  /// schermo molto alto perché ci stia tutto l'elenco.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const SetupMovesScreen(),
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          cubeConnectionProvider.overrideWithValue(connection),
          setupMovesPreferenceProvider.overrideWithValue(preference),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pump();
  }

  Finder row(SetupMovesEntry entry) => find.byKey(setupMovesRowKey(entry));

  /// Il testo dentro la riga della [entry].
  Finder inRow(SetupMovesEntry entry, String text) =>
      find.descendant(of: row(entry), matching: find.text(text));

  Finder chip(ExerciseCategory category) =>
      find.byKey(setupMovesSectionKey(category));

  bool isSelected(WidgetTester tester, ExerciseCategory category) =>
      tester.widget<ChoiceChip>(chip(category)).selected;

  /// Sceglie la sezione [category] toccando il suo pulsante.
  Future<void> chooseSection(
    WidgetTester tester,
    ExerciseCategory category,
  ) async {
    await tester.tap(chip(category));
    await tester.pumpAndSettle();
  }

  /// Dove sta, dall'alto, la riga della [entry].
  double rowTop(WidgetTester tester, SetupMovesEntry entry) =>
      tester.getTopLeft(row(entry)).dy;

  /// Le voci in uso di un tipo, nell'ordine dei dati.
  List<SetupMovesEntry> entriesOf(SetupMovesKind kind) => [
    for (final entry in preference.current.entries)
      if (entry.kind == kind) entry,
  ];

  /// Controlla che le righe visibili siano proprio quelle di [expected]: ogni
  /// altra voce dell'elenco non c'è, e di righe non ce ne sono altre.
  void expectShown(List<SetupMovesEntry> expected) {
    expect(expected, isNotEmpty);
    for (final entry in preference.current.entries) {
      expect(
        row(entry),
        expected.contains(entry) ? findsOneWidget : findsNothing,
        reason: '$entry',
      );
    }
    expect(find.byType(ListTile), findsNWidgets(expected.length));
  }

  Future<void> tapRow(WidgetTester tester, SetupMovesEntry entry) async {
    await tester.tap(row(entry));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// Dalla riga della [entry]: cancella il testo, scrive `R U` e salva.
  Future<void> rewriteWithRU(WidgetTester tester, SetupMovesEntry entry) async {
    await tapRow(tester, entry);
    await tapKey(tester, _clearKey);
    await tapKey(tester, ValueKey('notation-key-${NotationKey.right.name}'));
    await tapKey(tester, ValueKey('notation-key-${NotationKey.up.name}'));
    await tapKey(tester, _saveKey);
  }

  group('SetupMovesScreen: elenco', () {
    testWidgets('mostra il titolo e la spiegazione', (tester) async {
      await showScreen(tester);

      expect(find.text(AppStrings.sectionAlgorithms), findsOneWidget);
      expect(find.text(AppStrings.setupMovesIntro), findsOneWidget);
    });

    testWidgets('ha i pulsanti delle tre sezioni, in ordine', (tester) async {
      await showScreen(tester);

      final corners = [
        for (final category in ExerciseCategory.values)
          tester.getTopLeft(chip(category)),
      ];
      for (var i = 1; i < corners.length; i++) {
        expect(
          _readsAfter(corners[i], corners[i - 1]),
          isTrue,
          reason: '${ExerciseCategory.values[i]}',
        );
      }
      for (final category in ExerciseCategory.values) {
        expect(chip(category), findsOneWidget, reason: '$category');
        expect(
          find.descendant(
            of: chip(category),
            matching: find.text(AppStrings.setupMovesSection(category)),
          ),
          findsOneWidget,
          reason: '$category',
        );
      }
    });

    testWidgets('i pulsanti stanno sopra le righe', (tester) async {
      await showScreen(tester);

      final chipsBottom = tester.getBottomLeft(chip(ExerciseCategory.edges)).dy;
      expect(rowTop(tester, _edgeL), greaterThan(chipsBottom));
    });

    testWidgets('si comincia dagli spigoli', (tester) async {
      await showScreen(tester);

      expect(isSelected(tester, ExerciseCategory.edges), isTrue);
      expect(isSelected(tester, ExerciseCategory.corners), isFalse);
      expect(isSelected(tester, ExerciseCategory.algorithms), isFalse);
    });

    testWidgets('gli spigoli hanno i setup delle lettere e le scorciatoie', (
      tester,
    ) async {
      await showScreen(tester);

      expectShown([
        ...entriesOf(SetupMovesKind.edgeSetup),
        ...entriesOf(SetupMovesKind.edgeShortcut),
      ]);
    });

    testWidgets('le scorciatoie stanno in fondo agli spigoli', (tester) async {
      await showScreen(tester);

      final setupTops = [
        for (final entry in entriesOf(SetupMovesKind.edgeSetup))
          rowTop(tester, entry),
      ];
      final lastSetup = setupTops.reduce((a, b) => a > b ? a : b);
      for (final shortcut in entriesOf(SetupMovesKind.edgeShortcut)) {
        expect(rowTop(tester, shortcut), greaterThan(lastSetup));
      }
    });

    testWidgets('gli angoli hanno solo i setup delle lettere', (tester) async {
      await showScreen(tester);

      await chooseSection(tester, ExerciseCategory.corners);

      expectShown(entriesOf(SetupMovesKind.cornerSetup));
    });

    testWidgets('i soli algoritmi hanno gli scambi e la parità', (
      tester,
    ) async {
      await showScreen(tester);

      await chooseSection(tester, ExerciseCategory.algorithms);

      expectShown([
        ...entriesOf(SetupMovesKind.edgeAlgorithm),
        ...entriesOf(SetupMovesKind.cornerAlgorithm),
        ...entriesOf(SetupMovesKind.parityAlgorithm),
      ]);
    });

    testWidgets("nei soli algoritmi l'ordine è spigoli, angoli, parità", (
      tester,
    ) async {
      await showScreen(tester);

      await chooseSection(tester, ExerciseCategory.algorithms);

      final edge = rowTop(tester, const SetupMovesEntry.edgeAlgorithm());
      final corner = rowTop(tester, const SetupMovesEntry.cornerAlgorithm());
      final parity = rowTop(tester, const SetupMovesEntry.parityAlgorithm(0));
      expect(edge, lessThan(corner));
      expect(corner, lessThan(parity));
    });

    testWidgets('scegliendo una sezione si evidenzia solo il suo pulsante', (
      tester,
    ) async {
      await showScreen(tester);

      await chooseSection(tester, ExerciseCategory.corners);

      expect(isSelected(tester, ExerciseCategory.edges), isFalse);
      expect(isSelected(tester, ExerciseCategory.corners), isTrue);
      expect(isSelected(tester, ExerciseCategory.algorithms), isFalse);
    });

    testWidgets('le righe di una sezione spariscono cambiando sezione', (
      tester,
    ) async {
      await showScreen(tester);
      expect(row(_edgeL), findsOneWidget);

      await chooseSection(tester, ExerciseCategory.corners);
      expect(row(_edgeL), findsNothing);
      expect(row(_cornerV), findsOneWidget);

      await chooseSection(tester, ExerciseCategory.edges);
      expect(row(_edgeL), findsOneWidget);
      expect(row(_cornerV), findsNothing);
    });

    testWidgets('toccare la sezione già scelta non cambia niente', (
      tester,
    ) async {
      await showScreen(tester);
      final before = find.byType(ListTile).evaluate().length;

      await chooseSection(tester, ExerciseCategory.edges);

      expect(isSelected(tester, ExerciseCategory.edges), isTrue);
      expect(find.byType(ListTile), findsNWidgets(before));
    });

    testWidgets('ogni voce sta in una sezione e in una sola', (tester) async {
      await showScreen(tester);

      var total = 0;
      for (final category in ExerciseCategory.values) {
        await chooseSection(tester, category);
        total += find.byType(ListTile).evaluate().length;
      }

      expect(total, preference.current.entries.length);
    });

    testWidgets("il pulsante dell'esercizio sta sopra le sezioni", (
      tester,
    ) async {
      await showScreen(tester);

      final exerciseTop = tester.getTopLeft(find.byKey(setupExerciseOpenKey));
      for (final category in ExerciseCategory.values) {
        expect(exerciseTop.dy, lessThan(tester.getTopLeft(chip(category)).dy));
      }
    });

    testWidgets('una riga mostra il nome e le mosse in uso', (tester) async {
      await showScreen(tester);

      final label = AppStrings.setupMovesEntryLabel(_edgeL);
      final moves = SetupAlgorithm.parse(defaultEdgeSetups['L']!).toString();
      expect(inRow(_edgeL, label), findsOneWidget);
      expect(inRow(_edgeL, moves), findsOneWidget);
    });

    testWidgets('un setup senza mosse dice nessuna mossa', (tester) async {
      await showScreen(tester);

      expect(inRow(_edgeD, AppStrings.setupMovesNoMoves), findsOneWidget);
      await chooseSection(tester, ExerciseCategory.corners);
      expect(inRow(_cornerV, AppStrings.setupMovesNoMoves), findsOneWidget);
    });

    testWidgets("all'inizio nessuna voce è segnata come modificata", (
      tester,
    ) async {
      await showScreen(tester);

      for (final category in ExerciseCategory.values) {
        await chooseSection(tester, category);
        expect(find.text(AppStrings.setupMovesCustomized), findsNothing);
      }
    });

    testWidgets('una voce già modificata è segnata', (tester) async {
      preference.replace(
        preference.current.replaced(_edgeL, SetupAlgorithm.parse('R U')),
      );

      await showScreen(tester);

      expect(inRow(_edgeL, AppStrings.setupMovesCustomized), findsOneWidget);
      expect(inRow(_edgeL, 'R U'), findsOneWidget);
      expect(find.text(AppStrings.setupMovesCustomized), findsOneWidget);
    });

    testWidgets('una voce modificata si vede solo nella sua sezione', (
      tester,
    ) async {
      preference.replace(
        preference.current.replaced(_cornerV, SetupAlgorithm.parse('R U')),
      );

      await showScreen(tester);
      expect(find.text(AppStrings.setupMovesCustomized), findsNothing);

      await chooseSection(tester, ExerciseCategory.corners);
      expect(inRow(_cornerV, AppStrings.setupMovesCustomized), findsOneWidget);
    });
  });

  group('SetupMovesScreen: modifica di una voce', () {
    testWidgets('il tocco su una riga apre la sua modifica', (tester) async {
      await showScreen(tester);

      await tapRow(tester, _edgeL);

      expect(find.byType(SetupMovesEditScreen), findsOneWidget);
      expect(
        find.text(AppStrings.setupMovesEntryLabel(_edgeL)),
        findsOneWidget,
      );
    });

    testWidgets("salvando si torna all'elenco con la voce cambiata", (
      tester,
    ) async {
      await showScreen(tester);

      await rewriteWithRU(tester, _edgeL);

      expect(find.byType(SetupMovesEditScreen), findsNothing);
      expect(find.byType(SetupMovesScreen), findsOneWidget);
      expect(inRow(_edgeL, 'R U'), findsOneWidget);
      expect(inRow(_edgeL, AppStrings.setupMovesCustomized), findsOneWidget);
    });

    testWidgets('dopo la modifica resta la sezione che si stava vedendo', (
      tester,
    ) async {
      await showScreen(tester);
      await chooseSection(tester, ExerciseCategory.corners);

      await rewriteWithRU(tester, _cornerV);

      expect(isSelected(tester, ExerciseCategory.corners), isTrue);
      expect(row(_cornerV), findsOneWidget);
      expect(row(_edgeL), findsNothing);
    });

    testWidgets('salvando le mosse sono in uso e salvate sul telefono', (
      tester,
    ) async {
      await showScreen(tester);

      await rewriteWithRU(tester, _edgeL);

      expect(preference.current.algorithmOf(_edgeL).toString(), 'R U');
      expect(repository.setupMovesSaveCalls, 1);
      expect(repository.setupMoves!.algorithmOf(_edgeL).toString(), 'R U');
    });

    testWidgets("dopo il salvataggio un avviso dice che c'è", (tester) async {
      await showScreen(tester);

      await rewriteWithRU(tester, _edgeL);

      expect(find.text(AppStrings.setupMovesSaved), findsOneWidget);
    });

    testWidgets('se il telefono non salva, ce lo dice', (tester) async {
      repository.setupMovesFailure = StateError('scrittura fallita');
      await showScreen(tester);

      await rewriteWithRU(tester, _edgeL);

      expect(find.text(AppStrings.setupMovesNotPersisted), findsOneWidget);
      expect(find.text(AppStrings.setupMovesSaved), findsNothing);
      expect(inRow(_edgeL, 'R U'), findsOneWidget);
      expect(preference.current.algorithmOf(_edgeL).toString(), 'R U');
    });

    testWidgets('uscendo senza salvare non cambia niente', (tester) async {
      await showScreen(tester);
      final before = preference.current;
      await tapRow(tester, _edgeL);
      await tapKey(tester, _clearKey);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesScreen), findsOneWidget);
      expect(preference.current, before);
      expect(repository.setupMovesSaveCalls, 0);
      expect(find.text(AppStrings.setupMovesSaved), findsNothing);
      expect(find.text(AppStrings.setupMovesCustomized), findsNothing);
    });

    testWidgets('si può cambiare più di una voce', (tester) async {
      await showScreen(tester);

      await rewriteWithRU(tester, _edgeL);
      await chooseSection(tester, ExerciseCategory.corners);
      await rewriteWithRU(tester, _cornerV);

      expect(inRow(_cornerV, 'R U'), findsOneWidget);
      expect(inRow(_cornerV, AppStrings.setupMovesCustomized), findsOneWidget);
      await chooseSection(tester, ExerciseCategory.edges);
      expect(inRow(_edgeL, 'R U'), findsOneWidget);
      expect(inRow(_edgeL, AppStrings.setupMovesCustomized), findsOneWidget);
      expect(repository.setupMovesSaveCalls, 2);
    });
  });

  group('SetupMovesScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showScreen(tester);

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
      await showScreen(tester);

      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionAlgorithms) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });

    testWidgets('dalla schermata iniziale si apre la sezione', (tester) async {
      await showScreen(tester, home: const HomeScreen());

      await tester.tap(find.text(AppStrings.sectionAlgorithms));
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesScreen), findsOneWidget);
      expect(find.text(AppStrings.homeSoon), findsNothing);
    });
  });
}
