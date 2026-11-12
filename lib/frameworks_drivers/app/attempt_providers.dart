import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_presenter.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/scramble_service.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';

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
/// tramite il presenter (card #68). Per ora vive in memoria e riparte dallo
/// standard a ogni avvio; il salvataggio arriva con le preferenze (F8).
final orientationPreferenceProvider = Provider<OrientationPreference>(
  (ref) => OrientationPreference(),
);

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
  final orchestrator = SessionOrchestrator(
    ref.watch(connectionManagerProvider),
    ref.watch(methodConfigServiceProvider),
    generateScramble: ref.watch(scrambleGeneratorProvider),
    now: ref.watch(cubeClockProvider),
    screenWakeLock: ref.watch(screenWakeLockProvider),
    repository: repository,
    readOrientation: () => orientation.current,
  );
  ref.onDispose(orchestrator.dispose);
  return orchestrator;
});

/// Il presenter della schermata del tentativo, sopra l'orchestratore.
final attemptPresenterProvider = FutureProvider<AttemptPresenter>((ref) async {
  final orchestrator = await ref.watch(sessionOrchestratorProvider.future);
  final presenter = AttemptPresenter(
    orchestrator,
    now: ref.watch(cubeClockProvider),
    orientation: ref.watch(orientationPreferenceProvider),
  );
  ref.onDispose(presenter.dispose);
  return presenter;
});
