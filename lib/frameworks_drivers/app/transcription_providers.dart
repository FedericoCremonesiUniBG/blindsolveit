import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/transcription_presenter.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

// I provider della trascrizione delle mosse (card #74). A differenza di quelli
// del tentativo, vivono solo finché la schermata è aperta (`autoDispose`): la
// trascrizione non ha niente da conservare, e a ogni apertura riparte da zero,
// con l'orientamento che l'utente ha scelto in quel momento.

/// Il MoveTranscriptionService: ascolta le mosse del cubo connesso e le scrive
/// in notazione. Parte dall'orientamento scelto dall'utente per il tentativo
/// ([orientationPreferenceProvider]), che l'utente può cambiare a riposo senza
/// toccare la preferenza.
final transcriptionServiceProvider =
    Provider.autoDispose<MoveTranscriptionService>((ref) {
      final service = MoveTranscriptionService(
        ref.watch(connectionManagerProvider),
        initialOrientation: ref.watch(orientationPreferenceProvider).current,
      );
      ref.onDispose(service.dispose);
      return service;
    });

/// Il presenter della schermata della trascrizione, sopra il servizio.
final transcriptionPresenterProvider =
    Provider.autoDispose<TranscriptionPresenter>((ref) {
      final presenter = TranscriptionPresenter(
        ref.watch(transcriptionServiceProvider),
      );
      ref.onDispose(presenter.dispose);
      return presenter;
    });
