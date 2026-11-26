import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

/// Le setup moves e gli algoritmi che l'utente usa adesso, scelti nella
/// sezione che li gestisce.
///
/// Come `OrientationPreference`, ce n'è una sola per tutta l'app e vive in
/// memoria: il `SessionOrchestrator` la legge una volta per tentativo, quando
/// il cubo è risolto (parametro `readSetupMoves`), e ne tiene la copia nelle
/// preferenze del tentativo. Cambiare i dati durante un tentativo non lo
/// tocca: vale dal tentativo seguente, e la revisione di un tentativo già
/// fatto usa di norma i dati che aveva allora; la schermata di revisione può
/// rianalizzare la solve con quelli attuali (card #83), senza cambiarla.
///
/// Parte dai dati di default di Old Pochmann; i dati salvati dall'utente si
/// rimettono all'avvio dell'app (`UserPreferencesService.restore`), e si
/// salvano con `UserPreferencesService.saveSetupMoves`.
class SetupMovesPreference {
  /// Crea la preferenza con i dati [initial]; senza, quelli di default.
  SetupMovesPreference([SetupMovesData? initial])
    : _current = initial ?? defaultSetupMovesData;

  SetupMovesData _current;

  /// I dati in uso.
  SetupMovesData get current => _current;

  /// Mette in uso i dati [data], per i tentativi che partono da ora.
  void replace(SetupMovesData data) {
    _current = data;
  }
}
