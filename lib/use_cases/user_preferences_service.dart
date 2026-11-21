import 'package:blindsolveit/entities/setup_moves_data.dart';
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
///
/// L'esportazione legge ciò che l'app usa ([currentPreferences],
/// [currentSetupMoves]) e l'importazione lo sostituisce con
/// [applyPreferences] e [applySetupMoves]: a differenza di chi cambia una
/// scelta, queste due scrivono prima sul telefono e mettono in memoria solo
/// se la scrittura riesce, così un'importazione fallita non cambia niente.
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

  /// Le preferenze che l'app usa adesso: metodo, schema e orientazione in
  /// memoria.
  UserPreferences get currentPreferences => UserPreferences(
    method: _methodConfig.method,
    scheme: _methodConfig.scheme,
    orientation: _orientation.current,
  );

  /// Le setup moves e gli algoritmi che l'app usa adesso.
  SetupMovesData get currentSetupMoves => _setupMoves.current;

  /// Salva le preferenze in memoria (metodo, schema e orientazione) al posto
  /// di quelle salvate. Lancia l'errore del deposito se il salvataggio
  /// fallisce: la scelta in memoria resta valida per questa sessione.
  Future<void> savePreferences() {
    return _repository.savePreferences(currentPreferences);
  }

  /// Salva le setup moves e gli algoritmi in memoria al posto di quelli
  /// salvati. Lancia l'errore del deposito se il salvataggio fallisce: i dati
  /// in memoria restano in uso per questa sessione.
  Future<void> saveSetupMoves() {
    return _repository.saveSetupMoves(currentSetupMoves);
  }

  /// Sostituisce le preferenze con [preferences], come fa l'importazione: le
  /// salva al posto di quelle salvate e, se il salvataggio riesce, mette in
  /// memoria l'orientazione. Lancia l'errore del deposito se il salvataggio
  /// fallisce, e allora la memoria non cambia.
  ///
  /// Il metodo e lo schema si salvano ma non si mettono in memoria, come in
  /// [restore]: l'app ha un solo metodo e un solo schema.
  Future<void> applyPreferences(UserPreferences preferences) async {
    await _repository.savePreferences(preferences);
    _orientation.choose(preferences.orientation);
  }

  /// Sostituisce le setup moves e gli algoritmi con [data], come fa
  /// l'importazione: li salva al posto di quelli salvati e, se il salvataggio
  /// riesce, li mette in uso per i tentativi che partono da ora. Lancia
  /// l'errore del deposito se il salvataggio fallisce, e allora la memoria non
  /// cambia.
  Future<void> applySetupMoves(SetupMovesData data) async {
    await _repository.saveSetupMoves(data);
    _setupMoves.replace(data);
  }
}
