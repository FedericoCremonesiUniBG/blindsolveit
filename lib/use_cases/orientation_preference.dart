import 'package:blindsolveit/entities/orientation.dart';

/// L'orientazione con cui l'utente tiene il cubo da memo ed esecuzione in poi,
/// scelta nelle preferenze.
///
/// Lo scramble si esegue sempre con il bianco in alto e il verde davanti,
/// qualunque sia la scelta: l'orientazione vale dalla memo in poi e dà il
/// riferimento delle lettere, della vista 3D e delle mosse dell'utente.
///
/// Il `SessionOrchestrator` la legge una volta per tentativo, quando il cubo è
/// risolto (parametro `readOrientation`), e ne tiene la copia nelle
/// preferenze del tentativo. Cambiare la scelta durante un tentativo non lo
/// tocca: vale dal tentativo seguente.
///
/// La scelta vive in memoria e parte dallo standard; si salva sul telefono
/// con `UserPreferencesService.savePreferences` (la schermata del tentativo lo
/// chiede a ogni scelta) e si rimette all'avvio dell'app con
/// `UserPreferencesService.restore` (card #75).
class OrientationPreference {
  /// Crea la preferenza con l'orientazione [initial]; senza, lo standard.
  OrientationPreference([Orientation initial = Orientation.standard])
    : _current = initial;

  Orientation _current;

  /// L'orientazione scelta.
  Orientation get current => _current;

  /// Sceglie [orientation] per i tentativi che partono da ora.
  void choose(Orientation orientation) {
    _current = orientation;
  }
}
