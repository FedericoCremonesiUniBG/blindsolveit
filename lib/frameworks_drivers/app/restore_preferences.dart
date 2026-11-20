import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';

/// Rimette in memoria le preferenze che l'utente aveva salvato: l'orientazione
/// e le setup moves con gli algoritmi. Si chiama una volta all'avvio dell'app,
/// su [container], prima di mostrare la prima schermata.
///
/// Non lancia mai e non aspetta più di [timeout]: se il database non si apre,
/// non risponde o un dato è rovinato, l'app parte con i valori di default (per
/// le preferenze che non si leggono) e ogni scelta salvata dopo sostituisce
/// quella rovinata. Dà `true` se tutto si è letto, `false` altrimenti.
Future<bool> restoreUserPreferences(
  ProviderContainer container, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  try {
    return await Future<bool>(() async {
      final service = await container.read(
        userPreferencesServiceProvider.future,
      );
      return service.restore();
    }).timeout(timeout);
  } on Object {
    return false;
  }
}
