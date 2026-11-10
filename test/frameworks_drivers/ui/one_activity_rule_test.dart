import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';

import '../../fixtures/fake_cube_connection.dart';

/// Una sezione di prova: dalla schermata iniziale si apre una schermata con
/// la barra del titolo e un testo, e nient'altro.
AppSection _section(String name) => AppSection(
  title: 'Sezione $name',
  description: 'Descrizione $name',
  icon: Icons.star,
  builder: (_) => Scaffold(
    appBar: AppBar(title: Text('Schermata $name')),
    body: Center(child: Text('Contenuto $name')),
  ),
);

/// Conta le schermate aperte sopra le altre, per accorgersi di una
/// navigazione che non doveva avvenire.
final class _PushCounter extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
  }
}

/// La regola di concorrenza "una sola attività sulle mosse alla volta" (card
/// #65): per cominciarne una seconda bisogna chiudere quella in corso. Non c'è
/// un componente dedicato: la fanno rispettare la navigazione a hub della
/// card #56 (ogni sezione si apre sopra la schermata iniziale, senza barra in
/// basso) e i presenter delle attività (card #58 e #66). Questi test fissano
/// la parte di navigazione, perché una sezione nuova non la rompa senza
/// accorgersene.
void main() {
  late FakeCubeConnection connection;
  late _PushCounter observer;

  setUp(() {
    connection = FakeCubeConnection();
    observer = _PushCounter();
  });

  /// La schermata iniziale con la connessione finta, su uno schermo molto
  /// alto (vedi `home_screen_test.dart`). Senza [sections], quelle dell'app.
  Future<void> showHome(
    WidgetTester tester, {
    List<AppSection>? sections,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
        child: MaterialApp(
          navigatorObservers: [observer],
          home: HomeScreen(sections: sections),
        ),
      ),
    );
  }

  /// Controlla che la schermata [scaffold] non offra un modo per passare a
  /// un'altra sezione: né barra in basso, né menu laterale, né schede.
  void expectNoNavigationBar(Scaffold scaffold) {
    expect(scaffold.bottomNavigationBar, isNull);
    expect(scaffold.drawer, isNull);
    expect(scaffold.endDrawer, isNull);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(TabBar), findsNothing);
  }

  group('una sola attività sulle mosse alla volta', () {
    testWidgets('aperta una sezione, la schermata iniziale resta coperta', (
      tester,
    ) async {
      final first = _section('A');
      final second = _section('B');
      await showHome(tester, sections: [first, second]);

      await tester.tap(find.text(first.title));
      await tester.pumpAndSettle();

      expect(find.text('Contenuto A'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.text(second.title), findsNothing);
      expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    });

    testWidgets("un tocco dove stava un'altra sezione non ne apre nessuna", (
      tester,
    ) async {
      final first = _section('A');
      final second = _section('B');
      await showHome(tester, sections: [first, second]);
      final whereSecondWas = tester.getCenter(find.text(second.title));
      await tester.tap(find.text(first.title));
      await tester.pumpAndSettle();
      final pushesBefore = observer.pushes;

      await tester.tapAt(whereSecondWas);
      await tester.pumpAndSettle();

      expect(observer.pushes, pushesBefore);
      expect(find.text('Contenuto B'), findsNothing);
      expect(find.text('Contenuto A'), findsOneWidget);
    });

    testWidgets("per aprire un'altra sezione bisogna chiudere quella aperta", (
      tester,
    ) async {
      final first = _section('A');
      final second = _section('B');
      await showHome(tester, sections: [first, second]);
      await tester.tap(find.text(first.title));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Contenuto A'), findsNothing);
      expect(find.text(first.title), findsOneWidget);
      expect(find.text(second.title), findsOneWidget);

      await tester.tap(find.text(second.title));
      await tester.pumpAndSettle();

      expect(find.text('Contenuto B'), findsOneWidget);
      expect(find.text('Contenuto A'), findsNothing);
    });

    testWidgets(
      'la schermata iniziale non ha barra in basso, menu laterale né schede',
      (tester) async {
        await showHome(tester);

        expectNoNavigationBar(tester.widget<Scaffold>(find.byType(Scaffold)));
      },
    );

    testWidgets(
      'la vista del cubo non ha barra in basso, menu laterale né schede',
      (tester) async {
        await showHome(tester);

        await tester.tap(find.text(AppStrings.sectionCube));
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(
          find
              .descendant(
                of: find.byType(CubeScreen),
                matching: find.byType(Scaffold),
              )
              .first,
        );
        expectNoNavigationBar(scaffold);
      },
    );

    testWidgets("dalla vista del cubo non si raggiunge nessun'altra sezione", (
      tester,
    ) async {
      await showHome(tester);

      await tester.tap(find.text(AppStrings.sectionCube));
      await tester.pumpAndSettle();

      expect(find.byType(CubeScreen), findsOneWidget);
      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionCube) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
    });
  });
}
