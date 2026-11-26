import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

/// Come è andata la scrittura di una voce con [SetupMovesEditor.write].
enum SetupMovesSaveResult {
  /// Le mosse sono in uso e salvate sul telefono.
  saved,

  /// Le mosse sono in uso per questa sessione, ma il salvataggio sul telefono
  /// non è riuscito.
  notPersisted,

  /// Il testo è vuoto e la voce non può esserlo (un algoritmo, o il setup di
  /// una lettera che non è quella del bersaglio): non è cambiato niente.
  empty,

  /// Il testo non è una notazione valida: non è cambiato niente.
  invalid,

  /// La voce non esiste nei dati: non è cambiato niente.
  missing,
}

/// Cambia le setup moves e gli algoritmi che l'utente usa.
///
/// Lavora sulle mosse in uso ([SetupMovesPreference]) e sul loro salvataggio
/// sul telefono, che riceve come funzione [persist] (di norma
/// `UserPreferencesService.saveSetupMoves`). Una scrittura mette le mosse in
/// uso e poi le salva: le mosse nuove valgono dal tentativo seguente, perché
/// l'orchestratore le legge una volta per tentativo. Se il salvataggio
/// fallisce le mosse restano in uso fino alla chiusura dell'app.
///
/// Le voci non si aggiungono né si tolgono, si riscrivono: oggi ci sono le
/// setup moves di ogni lettera, le scorciatoie, i due algoritmi di scambio e
/// quelli di parità. Il setup della lettera del bersaglio (D per gli spigoli, V
/// per gli angoli) può essere vuoto, perché lo sticker sta già nel bersaglio;
/// quello delle altre lettere e un algoritmo no. Non controlla che le mosse
/// scritte facciano davvero ciò che la voce promette sul cubo: ciò che l'utente
/// scrive vale come l'ha scritto.
class SetupMovesEditor {
  /// Crea l'editor sulle mosse in uso [_preference]. [persist] salva sul
  /// telefono le mosse in uso e lancia un errore se non ci riesce.
  SetupMovesEditor(this._preference, {required this._persist});

  final SetupMovesPreference _preference;
  final Future<void> Function() _persist;

  /// Le mosse in uso adesso.
  SetupMovesData get data => _preference.current;

  /// Vero se la voce può avere zero mosse: solo il setup della lettera del
  /// bersaglio, D per gli spigoli e V per gli angoli, perché è la sola il cui
  /// sticker sta già nel bersaglio. Le altre lettere hanno bisogno di almeno
  /// una mossa, anche quelle dello stesso pezzo del bersaglio (E per gli
  /// spigoli, K e P per gli angoli): il loro sticker è un altro e il pezzo va
  /// capovolto o girato. Gli algoritmi e le scorciatoie non possono essere
  /// vuoti.
  static bool allowsEmpty(SetupMovesEntry entry) => switch (entry.kind) {
    SetupMovesKind.edgeSetup => entry.letter == edgeTargetLetter,
    SetupMovesKind.cornerSetup => entry.letter == cornerTargetLetter,
    SetupMovesKind.edgeShortcut ||
    SetupMovesKind.edgeAlgorithm ||
    SetupMovesKind.cornerAlgorithm ||
    SetupMovesKind.parityAlgorithm => false,
  };

  /// Le mosse di default della [entry], o null se i dati di default non
  /// hanno quella voce.
  SetupAlgorithm? defaultOf(SetupMovesEntry entry) =>
      defaultSetupMovesData.algorithmOf(entry);

  /// Vero se le mosse in uso della [entry] sono diverse da quelle di default.
  /// Una voce che non c'è non è modificata.
  bool isCustomized(SetupMovesEntry entry) {
    final current = data.algorithmOf(entry);
    return current != null && current != defaultOf(entry);
  }

  /// Scrive [notation] come mosse della [entry]: le mette in uso e le salva.
  /// Dà l'esito (vedi [SetupMovesSaveResult]): con `empty`, `invalid` e
  /// `missing` non cambia niente. Non lancia mai.
  Future<SetupMovesSaveResult> write(
    SetupMovesEntry entry,
    String notation,
  ) async {
    final SetupAlgorithm algorithm;
    try {
      algorithm = SetupAlgorithm.parse(notation);
    } on FormatException {
      return SetupMovesSaveResult.invalid;
    }
    if (algorithm.isEmpty && !allowsEmpty(entry)) {
      return SetupMovesSaveResult.empty;
    }
    if (data.algorithmOf(entry) == null) {
      return SetupMovesSaveResult.missing;
    }
    _preference.replace(data.replaced(entry, algorithm));
    try {
      await _persist();
    } on Object {
      return SetupMovesSaveResult.notPersisted;
    }
    return SetupMovesSaveResult.saved;
  }
}
