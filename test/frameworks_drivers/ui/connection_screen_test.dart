import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _busy = CubeConnectionException('cubo occupato');
const _noReply = CubeConnectionException('nessuna risposta');

void main() {
  late FakeCubeConnection connection;

  setUp(() {
    connection = FakeCubeConnection();
  });

  /// Un'app con la connessione finta e la schermata di connessione.
  Widget app() {
    return ProviderScope(
      overrides: [cubeConnectionProvider.overrideWithValue(connection)],
      child: const MaterialApp(home: ConnectionScreen()),
    );
  }

  /// Mostra la schermata su uno schermo abbastanza alto da contenerla tutta,
  /// senza bisogno di scorrere.
  Future<void> showScreen(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app());
  }

  /// Lascia arrivare gli eventi dei flussi e ridisegna la schermata.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await refresh(tester);
  }

  /// Tocca il cubo nell'elenco. Il presenter, prima di connettersi, aspetta
  /// che la ricerca finisca di chiudersi, e nei test dei widget quell'attesa
  /// si sblocca solo lasciando correre un istante il ciclo di eventi vero.
  Future<void> tapCube(WidgetTester tester) async {
    await tester.tap(find.text(_cube.name));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await refresh(tester);
  }

  /// Avvia la ricerca, trova il cubo e lo tocca: a fine funzione il cubo è
  /// connesso e la schermata chiede se lo stato coincide.
  Future<void> connectCube(WidgetTester tester) async {
    await showScreen(tester);
    await tapText(tester, AppStrings.connectionStart);
    connection.findCube(_cube);
    await refresh(tester);
    await tapCube(tester);
  }

  group('ricerca', () {
    testWidgets('all\'inizio offre il pulsante Connect', (tester) async {
      await showScreen(tester);

      expect(find.text(AppStrings.connectionDisconnected), findsOneWidget);
      expect(find.text(AppStrings.connectionStart), findsOneWidget);
      expect(connection.calls, isEmpty);
    });

    testWidgets('Connect avvia la ricerca', (tester) async {
      await showScreen(tester);

      await tapText(tester, AppStrings.connectionStart);

      expect(connection.calls, ['findCubes']);
      expect(find.text(AppStrings.connectionInstructions), findsOneWidget);
      expect(find.text(AppStrings.connectionNoCubes), findsOneWidget);
      expect(find.text(AppStrings.connectionStart), findsNothing);
    });

    testWidgets('i cubi trovati compaiono nell\'elenco', (tester) async {
      await showScreen(tester);
      await tapText(tester, AppStrings.connectionStart);

      connection.findCube(_cube);
      await refresh(tester);

      expect(find.text(_cube.name), findsOneWidget);
      expect(find.text(AppStrings.connectionNoCubes), findsNothing);
    });

    testWidgets('Fermare la ricerca la ferma davvero', (tester) async {
      await showScreen(tester);
      await tapText(tester, AppStrings.connectionStart);

      await tapText(tester, AppStrings.connectionStopSearch);

      expect(connection.isSearching, isFalse);
      expect(find.text(AppStrings.connectionStart), findsOneWidget);
    });

    testWidgets('un errore della ricerca mostra l\'avviso', (tester) async {
      await showScreen(tester);
      await tapText(tester, AppStrings.connectionStart);

      connection.failSearch(StateError('bluetooth spento'));
      await refresh(tester);

      expect(find.text(AppStrings.connectionSearchFailed), findsOneWidget);
      expect(find.text(AppStrings.connectionStart), findsOneWidget);
    });

    testWidgets('uscire dalla schermata ferma la ricerca', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [cubeConnectionProvider.overrideWithValue(connection)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ConnectionScreen()),
                ),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
      await tapText(tester, AppStrings.connectionStart);
      expect(connection.isSearching, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(connection.isSearching, isFalse);
    });
  });

  group('connessione', () {
    testWidgets('durante la connessione mostra il cubo', (tester) async {
      connection.connectGate = Completer<void>();
      await showScreen(tester);
      await tapText(tester, AppStrings.connectionStart);
      connection.findCube(_cube);
      await refresh(tester);

      await tapCube(tester);

      expect(
        find.text(AppStrings.connectionConnecting(_cube.name)),
        findsOneWidget,
      );
      connection.connectGate!.complete();
      await refresh(tester);
    });

    testWidgets('un cubo toccato si connette', (tester) async {
      await connectCube(tester);

      expect(connection.calls.take(2).toList(), [
        'findCubes',
        'connect GANi4_prova',
      ]);
      expect(
        find.text(AppStrings.connectionConnected(_cube.name)),
        findsOneWidget,
      );
      expect(find.text(AppStrings.connectionAskMatch), findsOneWidget);
      expect(find.byType(FlatNetView), findsOneWidget);
    });

    testWidgets('una connessione fallita mostra i consigli', (tester) async {
      connection.connectFailure = _busy;

      await connectCube(tester);

      expect(
        find.text(AppStrings.connectionFailed(_cube.name)),
        findsOneWidget,
      );
      expect(find.text(AppStrings.connectionFailedAdvice), findsOneWidget);
      expect(find.text(AppStrings.connectionSearchAgain), findsOneWidget);
    });

    testWidgets('Disconnettere riporta al pulsante Connect', (tester) async {
      await connectCube(tester);

      await tapText(tester, AppStrings.connectionDisconnect);

      expect(find.text(AppStrings.connectionDisconnected), findsOneWidget);
      expect(find.text(AppStrings.connectionStart), findsOneWidget);
    });

    testWidgets('mostra il livello della batteria', (tester) async {
      await connectCube(tester);

      connection.emitBattery(80);
      await refresh(tester);

      expect(find.text(AppStrings.connectionBattery(80)), findsOneWidget);
    });
  });

  group('verifica dello stato', () {
    testWidgets('se coincide mostra lo stato del cubo', (tester) async {
      await connectCube(tester);

      await tapText(tester, AppStrings.connectionMatchYes);

      expect(find.text(AppStrings.connectionKnownState), findsOneWidget);
      expect(find.byType(FlatNetView), findsOneWidget);
      expect(find.text(AppStrings.connectionSolved), findsOneWidget);
      expect(connection.state.isSolved, isTrue);
    });

    testWidgets('se non coincide e non è risolto', (tester) async {
      await connectCube(tester);

      await tapText(tester, AppStrings.connectionMatchNo);
      expect(find.text(AppStrings.connectionAskSolved), findsOneWidget);
      await tapText(tester, AppStrings.connectionSolvedNo);

      expect(find.text(AppStrings.connectionUnknownState), findsOneWidget);
      expect(find.byType(FlatNetView), findsNothing);
    });

    testWidgets('Cubo risolto rende noto lo stato risolto', (tester) async {
      await connectCube(tester);
      await tapText(tester, AppStrings.connectionMatchNo);
      await tapText(tester, AppStrings.connectionSolvedNo);

      await tapText(tester, AppStrings.connectionSolved);

      expect(connection.state.isSolved, isTrue);
      expect(find.text(AppStrings.connectionKnownState), findsOneWidget);
      expect(find.byType(FlatNetView), findsOneWidget);
    });

    testWidgets('se il cubo non risponde, si riprova', (tester) async {
      connection.proposedStateFailure = _noReply;
      await connectCube(tester);
      expect(find.text(AppStrings.connectionStateFailed), findsOneWidget);

      connection.proposedStateFailure = null;
      await tapText(tester, AppStrings.connectionRetry);

      expect(find.text(AppStrings.connectionAskMatch), findsOneWidget);
    });
  });
}
