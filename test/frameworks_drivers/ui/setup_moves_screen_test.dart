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
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _edgeD = SetupMovesEntry.edgeSetup('D');
const _cornerV = SetupMovesEntry.cornerSetup('V');
const _saveKey = ValueKey('setup-edit-save');
const _clearKey = ValueKey('notation-clear');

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

    testWidgets('mostra i cinque gruppi di voci', (tester) async {
      await showScreen(tester);

      final groups = {
        for (final kind in SetupMovesKind.values)
          AppStrings.setupMovesGroup(kind),
      };
      expect(groups, hasLength(5));
      for (final group in groups) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
    });

    testWidgets('ha una riga per ogni voce', (tester) async {
      await showScreen(tester);

      expect(
        find.byType(ListTile),
        findsNWidgets(preference.current.entries.length),
      );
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
      expect(inRow(_cornerV, AppStrings.setupMovesNoMoves), findsOneWidget);
    });

    testWidgets("all'inizio nessuna voce è segnata come modificata", (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.setupMovesCustomized), findsNothing);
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
      await rewriteWithRU(tester, _cornerV);

      expect(inRow(_edgeL, 'R U'), findsOneWidget);
      expect(inRow(_cornerV, 'R U'), findsOneWidget);
      expect(find.text(AppStrings.setupMovesCustomized), findsNWidgets(2));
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
