import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _busy = CubeConnectionException('cubo occupato');

void main() {
  late FakeCubeConnection connection;

  setUp(() {
    connection = FakeCubeConnection();
  });

  /// Una sezione di prova, disponibile: apre una schermata con un testo.
  final available = AppSection(
    title: 'Sezione pronta',
    description: 'Una sezione che si apre',
    icon: Icons.star,
    builder: (_) => const Scaffold(body: Text('schermata di prova')),
  );

  /// Una sezione di prova, non ancora disponibile.
  const upcoming = AppSection(
    title: 'Sezione futura',
    description: 'Una sezione che arriverà',
    icon: Icons.star_border,
  );

  /// La schermata iniziale con la connessione finta, su uno schermo molto alto:
  /// nei test il carattere è largo e le descrizioni vanno a capo, quindi le
  /// schede sono alte e l'elenco, che costruisce solo quelle visibili, non le
  /// costruirebbe tutte. Senza [sections], quelle dell'app.
  Future<void> showHome(
    WidgetTester tester, {
    List<AppSection>? sections,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
        child: MaterialApp(home: HomeScreen(sections: sections)),
      ),
    );
  }

  /// Lascia arrivare gli eventi dei flussi e ridisegna la schermata.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Connette il cubo con il presenter della connessione, come fa la
  /// schermata di connessione, e lascia arrivare gli eventi. Il presenter
  /// aspetta un istante del ciclo di eventi vero prima di connettersi.
  Future<void> connectCube(WidgetTester tester) async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    unawaited(container.read(connectionPresenterProvider).connect(_cube));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await refresh(tester);
  }

  group('sezioni', () {
    testWidgets('elenca le sezioni previste, con la loro descrizione', (
      tester,
    ) async {
      await showHome(tester);

      for (final section in AppSections.all) {
        expect(find.text(section.title), findsOneWidget);
        expect(find.text(section.description), findsOneWidget);
      }
    });

    testWidgets('una sezione disponibile apre la sua schermata', (
      tester,
    ) async {
      await showHome(tester, sections: [available]);

      await tester.tap(find.text(available.title));
      await tester.pumpAndSettle();

      expect(find.text('schermata di prova'), findsOneWidget);
    });

    testWidgets('una sezione disponibile è accesa e senza In arrivo', (
      tester,
    ) async {
      await showHome(tester, sections: [available]);

      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, available.title),
      );

      expect(tile.enabled, isTrue);
      expect(tile.onTap, isNotNull);
      expect(find.text(AppStrings.homeSoon), findsNothing);
    });

    testWidgets('una sezione non ancora disponibile è spenta', (tester) async {
      await showHome(tester, sections: [upcoming]);

      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, upcoming.title),
      );

      expect(tile.enabled, isFalse);
      expect(tile.onTap, isNull);
      expect(find.text(AppStrings.homeSoon), findsOneWidget);
    });

    testWidgets('il tocco su una sezione spenta non apre niente', (
      tester,
    ) async {
      await showHome(tester, sections: [upcoming]);

      await tester.tap(find.text(upcoming.title));
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('la vista del cubo apre la schermata del cubo', (tester) async {
      await showHome(tester);

      await tester.tap(find.text(AppStrings.sectionCube));
      await tester.pumpAndSettle();

      expect(find.byType(CubeScreen), findsOneWidget);
    });
  });

  group('spazi tra le schede', () {
    /// La scheda che contiene il testo [text].
    Finder cardOf(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(Card));

    /// Lo spazio in verticale tra la scheda [above] e la scheda [below].
    double gap(WidgetTester tester, Finder above, Finder below) =>
        tester.getTopLeft(below).dy - tester.getBottomLeft(above).dy;

    testWidgets("tra Dati e Guida c'è lo spazio che sta sotto il cubo", (
      tester,
    ) async {
      await showHome(tester);

      final afterCubeCard = gap(
        tester,
        cardOf(AppStrings.connectionDisconnected),
        cardOf(AppStrings.sectionCube),
      );
      final beforeGuide = gap(
        tester,
        cardOf(AppStrings.sectionData),
        cardOf(AppStrings.sectionGuide),
      );

      expect(beforeGuide, closeTo(afterCubeCard, 0.01));
    });

    testWidgets('le altre sezioni restano più vicine tra loro', (tester) async {
      await showHome(tester);

      final beforeGuide = gap(
        tester,
        cardOf(AppStrings.sectionData),
        cardOf(AppStrings.sectionGuide),
      );
      final between = gap(
        tester,
        cardOf(AppStrings.sectionCube),
        cardOf(AppStrings.sectionAttempt),
      );

      // Il margine di una scheda fa parte della scheda stessa: tra due schede
      // vicine lo spazio è zero.
      expect(between, greaterThanOrEqualTo(0));
      expect(between, lessThan(beforeGuide));
    });

    testWidgets('la guida resta dopo Dati, in fondo alla schermata', (
      tester,
    ) async {
      await showHome(tester);

      final data = tester.getTopLeft(cardOf(AppStrings.sectionData)).dy;
      final guide = tester.getTopLeft(cardOf(AppStrings.sectionGuide)).dy;

      expect(guide, greaterThan(data));
    });
  });

  group('stato del cubo', () {
    testWidgets('a cubo non connesso invita a connetterlo', (tester) async {
      await showHome(tester);

      expect(find.text(AppStrings.connectionDisconnected), findsOneWidget);
      expect(find.text(AppStrings.connectionOpen), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth_disabled), findsOneWidget);
    });

    testWidgets('la scheda apre la schermata di connessione', (tester) async {
      await showHome(tester);

      await tester.tap(find.text(AppStrings.connectionDisconnected));
      await tester.pumpAndSettle();

      expect(find.byType(ConnectionScreen), findsOneWidget);
      expect(find.text(AppStrings.connectionStart), findsOneWidget);
    });

    testWidgets('durante la connessione dice a quale cubo', (tester) async {
      connection.connectGate = Completer<void>();
      await showHome(tester);

      await connectCube(tester);

      expect(
        find.text(AppStrings.connectionConnecting(_cube.name)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.bluetooth_searching), findsOneWidget);
      connection.connectGate!.complete();
      await refresh(tester);
    });

    testWidgets('a cubo connesso dice quale e il livello della batteria', (
      tester,
    ) async {
      await showHome(tester);

      await connectCube(tester);
      connection.emitBattery(80);
      await refresh(tester);

      expect(
        find.text(AppStrings.connectionConnected(_cube.name)),
        findsOneWidget,
      );
      expect(find.text(AppStrings.connectionBattery(80)), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth_connected), findsOneWidget);
    });

    testWidgets('una connessione fallita lo dice e invita a riprovare', (
      tester,
    ) async {
      connection.connectFailure = _busy;
      await showHome(tester);

      await connectCube(tester);

      expect(
        find.text(AppStrings.connectionFailed(_cube.name)),
        findsOneWidget,
      );
      expect(find.text(AppStrings.connectionOpen), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth_disabled), findsOneWidget);
    });

    testWidgets('una disconnessione riporta la scheda a cubo non connesso', (
      tester,
    ) async {
      await showHome(tester);
      await connectCube(tester);

      connection.dropConnection();
      await refresh(tester);

      expect(find.text(AppStrings.connectionDisconnected), findsOneWidget);
      expect(
        find.text(AppStrings.connectionConnected(_cube.name)),
        findsNothing,
      );
    });
  });
}
