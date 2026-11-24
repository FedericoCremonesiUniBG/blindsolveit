import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_presenter.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/scramble_service.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

// I provider del tentativo cronometrato (card #66). Come in
// `cube_providers.dart`, ognuno crea il suo oggetto la prima volta che lo si
// legge e lo chiude con il ProviderScope; i test sostituiscono un anello della
// catena con `overrideWithValue` o `overrideWith`.
//
// L'orchestratore e il presenter dipendono dal deposito dei dati, che si apre
// in modo asincrono: sono dei FutureProvider, e la schermata aspetta che siano
// pronti.

/// Il metodo e lo schema di lettere in uso: quelli predefiniti, Old Pochmann
/// con lo schema Speffz. La scelta dell'utente arriva con la fase F8.
final methodConfigServiceProvider = Provider<MethodConfigService>(
  (ref) => MethodConfigService(),
);

/// L'orientamento scelto dall'utente: uno solo per tutta l'app, letto
/// dall'orchestratore a ogni tentativo e scelto dalla schermata del tentativo
/// tramite il presenter (card #68). Vive in memoria; a ogni scelta il
/// presenter lo salva sul telefono e all'avvio dell'app
/// `restoreUserPreferences` rimette quello salvato (card #75).
final orientationPreferenceProvider = Provider<OrientationPreference>(
  (ref) => OrientationPreference(),
);

/// Le setup moves e gli algoritmi in uso: uno solo per tutta l'app, letto
/// dall'orchestratore a ogni tentativo. Parte dai dati di default di Old
/// Pochmann; i dati salvati si rimettono all'avvio con `restoreUserPreferences`
/// e la sezione che li gestisce li cambia e li salva (card #75).
final setupMovesPreferenceProvider = Provider<SetupMovesPreference>(
  (ref) => SetupMovesPreference(),
);

/// Il servizio che legge e salva sul telefono le preferenze in memoria:
/// orientazione, setup moves e algoritmi (metodo e schema si salvano con le
/// preferenze). Usa il deposito dei dati.
final userPreferencesServiceProvider = FutureProvider<UserPreferencesService>((
  ref,
) async {
  final repository = await ref.watch(userDataRepositoryProvider.future);
  return UserPreferencesService(
    repository,
    methodConfig: ref.watch(methodConfigServiceProvider),
    orientation: ref.watch(orientationPreferenceProvider),
    setupMoves: ref.watch(setupMovesPreferenceProvider),
  );
});

/// Chi dà lo scramble: di norma `ScrambleService.randomScramble`, che lo
/// calcola in un isolate. È una funzione sola, così i test ne danno una finta.
final scrambleGeneratorProvider = Provider<Future<List<Move>> Function()>(
  (ref) => ScrambleService().randomScramble,
);

/// Il SessionOrchestrator, uno solo per tutta l'app: ascolta il cubo e conduce
/// il tentativo. Usa l'orologio condiviso [cubeClockProvider], lo stesso del
/// connettore, e il blocco dello schermo [screenWakeLockProvider].
final sessionOrchestratorProvider = FutureProvider<SessionOrchestrator>((
  ref,
) async {
  final repository = await ref.watch(userDataRepositoryProvider.future);
  final orientation = ref.watch(orientationPreferenceProvider);
  final setupMoves = ref.watch(setupMovesPreferenceProvider);
  final orchestrator = SessionOrchestrator(
    ref.watch(connectionManagerProvider),
    ref.watch(methodConfigServiceProvider),
    generateScramble: ref.watch(scrambleGeneratorProvider),
    now: ref.watch(cubeClockProvider),
    screenWakeLock: ref.watch(screenWakeLockProvider),
    repository: repository,
    readOrientation: () => orientation.current,
    readSetupMoves: () => setupMoves.current,
  );
  ref.onDispose(orchestrator.dispose);
  return orchestrator;
});

/// Il presenter della schermata del tentativo, sopra l'orchestratore. A ogni
/// scelta dell'orientamento salva le preferenze sul telefono, senza aspettare:
/// se il salvataggio non riesce la scelta vale lo stesso per questa sessione.
///
/// Collega il tentativo alla vista 3D del cubo connesso: da memo ed esecuzione
/// la vista mostra il cubo nell'orientamento scelto, e alla fine del tentativo
/// (tocco, interruzione, uscita dalla schermata) torna allo standard (card
/// #81).
final attemptPresenterProvider = FutureProvider<AttemptPresenter>((ref) async {
  final orchestrator = await ref.watch(sessionOrchestratorProvider.future);
  final preferences = await ref.watch(userPreferencesServiceProvider.future);
  final liveCube = ref.watch(liveCubePresenterProvider);
  final presenter = AttemptPresenter(
    orchestrator,
    now: ref.watch(cubeClockProvider),
    orientation: ref.watch(orientationPreferenceProvider),
    onOrientationChosen: (_) =>
        unawaited(preferences.savePreferences().catchError((Object _) {})),
    onViewOrientation: liveCube.holdAs,
  );
  ref.onDispose(presenter.dispose);
  return presenter;
});
