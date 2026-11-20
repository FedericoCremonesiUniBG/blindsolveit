import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

/// Legge e salva sul telefono le preferenze che l'app tiene in memoria: il
/// metodo, lo schema di lettere, l'orientazione e le setup moves con gli
/// algoritmi.
///
/// Le preferenze in memoria ([MethodConfigService], [OrientationPreference] e
/// [SetupMovesPreference]) restano la fonte per tutta l'app: questo servizio
/// le riempie all'avvio con [restore] e ne scrive lo stato attuale con
/// [savePreferences] e [saveSetupMoves]. Non le cambia mai al momento di
/// salvare: chi cambia una scelta la mette prima in memoria, poi chiede di
/// salvarla.
///
/// Le preferenze (metodo, schema, orientazione) e le setup moves sono due
/// categorie di dati e si salvano separate, perché l'esportazione lavora per
/// categoria. Il metodo e lo schema si salvano insieme alle altre ma non si
/// rimettono ancora in memoria: oggi l'app ha un solo metodo e un solo
/// schema, e non c'è una scelta.
class UserPreferencesService {
  /// Crea il servizio sul deposito [_repository] e sulle preferenze in
  /// memoria date.
  UserPreferencesService(
    this._repository, {
    required this._methodConfig,
    required this._orientation,
    required this._setupMoves,
  });

  final IUserDataRepository _repository;
  final MethodConfigService _methodConfig;
  final OrientationPreference _orientation;
  final SetupMovesPreference _setupMoves;

  /// Rimette in memoria ciò che l'utente aveva salvato: l'orientazione e le
  /// setup moves con gli algoritmi. Un dato mai salvato lascia il valore che
  /// c'è (il default).
  ///
  /// Le due categorie si leggono ognuna per conto suo: se una non si legge
  /// (il database non risponde, il dato è rovinato) resta il suo valore di
  /// default e si legge comunque l'altra. Dà `true` se tutte e due si sono
  /// lette, `false` se almeno una no. Non lancia mai, perché l'app deve
  /// partire comunque; il dato rovinato resta nel database fino al salvataggio
  /// seguente.
  Future<bool> restore() async {
    var complete = true;
    try {
      final saved = await _repository.loadPreferences();
      if (saved != null) {
        _orientation.choose(saved.orientation);
      }
    } on Object {
      complete = false;
    }
    try {
      final saved = await _repository.loadSetupMoves();
      if (saved != null) {
        _setupMoves.replace(saved);
      }
    } on Object {
      complete = false;
    }
    return complete;
  }

  /// Salva le preferenze in memoria (metodo, schema e orientazione) al posto
  /// di quelle salvate. Lancia l'errore del deposito se il salvataggio
  /// fallisce: la scelta in memoria resta valida per questa sessione.
  Future<void> savePreferences() {
    return _repository.savePreferences(
      UserPreferences(
        method: _methodConfig.method,
        scheme: _methodConfig.scheme,
        orientation: _orientation.current,
      ),
    );
  }

  /// Salva le setup moves e gli algoritmi in memoria al posto di quelli
  /// salvati. Lancia l'errore del deposito se il salvataggio fallisce: i dati
  /// in memoria restano in uso per questa sessione.
  Future<void> saveSetupMoves() {
    return _repository.saveSetupMoves(_setupMoves.current);
  }
}
