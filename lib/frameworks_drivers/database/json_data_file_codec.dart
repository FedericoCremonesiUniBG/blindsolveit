import 'dart:convert';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/frameworks_drivers/database/attempt_codec.dart';
import 'package:blindsolveit/frameworks_drivers/database/setup_moves_codec.dart';
import 'package:blindsolveit/frameworks_drivers/database/word_associations_codec.dart';
import 'package:blindsolveit/use_cases/interfaces/i_data_file_codec.dart';

/// Il formato dei file di esportazione: un testo JSON con l'intestazione e i
/// dati di una sola categoria, che si legge anche con un editor di testo.
///
/// ```json
/// {
///   "app": "BlindSolveIT",
///   "category": "associations",
///   "version": 1,
///   "data": { "lines": ["EF: Elefante", "WF: Wi-Fi"] }
/// }
/// ```
///
/// - **Intestazione:** `app` (sempre `BlindSolveIT`), `category` (la chiave di
///   `DataCategory`) e `version` (la versione del formato, oggi 1). Un file di
///   un'altra app, di un'altra categoria o di una versione che il codice non
///   conosce non si legge: così un file scelto per sbaglio non sostituisce
///   dati con dati diversi da quelli attesi.
/// - **Preferenze:** `method`, `letterScheme` e `orientation`, nei formati di
///   [AttemptCodec].
/// - **Setup moves e associazioni:** `lines`, le righe del testo di
///   [SetupMovesCodec] e di [WordAssociationsCodec], così le due categorie
///   hanno nel file lo stesso formato che hanno nel database.
/// - **Solve:** `solves`, un oggetto per solve con l'istante di salvataggio
///   (`savedAt`, millisecondi dal 1970 in UTC), lo scramble, le preferenze,
///   i tre istanti (`memoStartedAt`, `executionStartedAt`, `endedAt`),
///   l'`outcome`, la `note`, le `causes` scelte dall'utente (un elenco di
///   nomi di cause, vuoto se non ne ha scelte; i file scritti prima della card
///   #85 hanno `cause`, una sola o nulla, e si leggono ancora) e le mosse
///   (`moves`, un testo con `mossa@istante` separate da uno spazio, per
///   esempio `R@2000 U'@2100`).
///   Le setup moves e gli algoritmi, uguali per quasi tutte le solve, stanno
///   una volta sola in `setupMovesSets` e ogni solve rimanda al suo insieme
///   con l'indice `setupMoves` (`null` per le solve fatte prima che si
///   salvassero). L'id non si scrive: l'importazione ne dà di nuovi.
///
/// Leggere un file che il formato non riconosce lancia un [FormatException],
/// anche per un istante fuori ordine o una mossa non valida, e non dà mai dati
/// a metà.
class JsonDataFileCodec implements IDataFileCodec {
  const JsonDataFileCodec();

  /// Il nome dell'app nell'intestazione.
  static const String appName = 'BlindSolveIT';

  /// La versione del formato che questo codice scrive e legge.
  static const int formatVersion = 1;

  @override
  String encode(DataPackage package) {
    final document = <String, Object?>{
      'app': appName,
      'category': package.category.key,
      'version': formatVersion,
      'data': _encodeData(package),
    };
    return const JsonEncoder.withIndent('  ').convert(document);
  }

  @override
  DataPackage decode(DataCategory category, String text) {
    final Object? root;
    try {
      // Alcuni editor aprono il file con il segno di inizio (U+FEFF).
      root = jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
    } on FormatException {
      throw const FormatException('Il file non è un testo JSON valido');
    }
    final document = _object(root, 'file');
    if (document['app'] != appName) {
      throw const FormatException("Il file non è un'esportazione di $appName");
    }
    if (_string(document, 'category') != category.key) {
      throw const FormatException(
        "Il file contiene un'altra categoria di dati",
      );
    }
    final version = _int(document, 'version');
    if (version != formatVersion) {
      throw FormatException('Versione del file non supportata: $version');
    }
    final data = _object(document['data'], 'data');
    return switch (category) {
      DataCategory.solves => _decodeSolves(data),
      DataCategory.preferences => PreferencesPackage(
        UserPreferences(
          method: AttemptCodec.decodeMethod(_string(data, 'method')),
          scheme: AttemptCodec.decodeScheme(_string(data, 'letterScheme')),
          orientation: AttemptCodec.decodeOrientation(
            _string(data, 'orientation'),
          ),
        ),
      ),
      DataCategory.setupMoves => SetupMovesPackage(
        SetupMovesCodec.decode(_linesText(data['lines'], 'lines')),
      ),
      DataCategory.associations => AssociationsPackage(
        WordAssociationsCodec.decode(_linesText(data['lines'], 'lines')),
      ),
    };
  }

  // Scrittura

  static Map<String, Object?> _encodeData(DataPackage package) {
    return switch (package) {
      SolvesPackage(:final solves) => _encodeSolves(solves),
      PreferencesPackage(:final preferences) => {
        'method': AttemptCodec.encodeMethod(preferences.method),
        'letterScheme': AttemptCodec.encodeScheme(preferences.scheme),
        'orientation': AttemptCodec.encodeOrientation(preferences.orientation),
      },
      SetupMovesPackage(:final data) => {
        'lines': _lines(SetupMovesCodec.encode(data)),
      },
      AssociationsPackage(:final associations) => {
        'lines': _lines(WordAssociationsCodec.encode(associations)),
      },
    };
  }

  static Map<String, Object?> _encodeSolves(List<SavedAttempt> solves) {
    // Le setup moves uguali si scrivono una volta sola, nell'ordine in cui le
    // solve le incontrano.
    final sets = <SetupMovesData, int>{};
    final encoded = <Map<String, Object?>>[];
    for (final solve in solves) {
      final setup = solve.attempt.preferences.setupMoves;
      final index = setup == null
          ? null
          : sets.putIfAbsent(setup, () => sets.length);
      encoded.add(_encodeSolve(solve, index));
    }
    return {
      'setupMovesSets': [
        for (final data in sets.keys) _lines(SetupMovesCodec.encode(data)),
      ],
      'solves': encoded,
    };
  }

  static Map<String, Object?> _encodeSolve(
    SavedAttempt solve,
    int? setupIndex,
  ) {
    final attempt = solve.attempt;
    final preferences = attempt.preferences;
    return {
      'savedAt': solve.savedAt.toUtc().millisecondsSinceEpoch,
      'scramble': AttemptCodec.encodeMoves(attempt.scramble),
      'method': AttemptCodec.encodeMethod(preferences.method),
      'letterScheme': AttemptCodec.encodeScheme(preferences.scheme),
      'orientation': AttemptCodec.encodeOrientation(preferences.orientation),
      'setupMoves': setupIndex,
      'memoStartedAt': attempt.memoStartedAt,
      'executionStartedAt': attempt.executionStartedAt,
      'endedAt': attempt.endedAt,
      'outcome': solve.outcome.name,
      'note': solve.note,
      'causes': [
        for (final cause in ErrorCause.values)
          if (solve.userCauses.contains(cause)) AttemptCodec.encodeCause(cause),
      ],
      'moves': [
        for (final timed in attempt.moves)
          '${AttemptCodec.encodeMove(timed.move)}@${timed.timestamp}',
      ].join(' '),
    };
  }

  /// Le righe di [text], nessuna se il testo è vuoto.
  static List<String> _lines(String text) =>
      text.isEmpty ? const <String>[] : text.split('\n');

  // Lettura

  static SolvesPackage _decodeSolves(Map<String, Object?> data) {
    final sets = [
      for (final item in _list(data['setupMovesSets'], 'setupMovesSets'))
        SetupMovesCodec.decode(_linesText(item, 'setupMovesSets')),
    ];
    return SolvesPackage([
      for (final item in _list(data['solves'], 'solves'))
        _decodeSolve(_object(item, 'solves'), sets),
    ]);
  }

  static SavedAttempt _decodeSolve(
    Map<String, Object?> map,
    List<SetupMovesData> sets,
  ) {
    final setupIndex = _intOrNull(map, 'setupMoves');
    if (setupIndex != null && (setupIndex < 0 || setupIndex >= sets.length)) {
      throw FormatException('Setup moves inesistenti: $setupIndex');
    }
    final timedMoves = _decodeTimedMoves(_string(map, 'moves'));
    final causes = _decodeCauses(map);
    // I costruttori delle entità rifiutano i dati incoerenti con un
    // ArgumentError: per chi legge un file è un file non valido.
    try {
      return SavedAttempt(
        id: 0,
        savedAt: DateTime.fromMillisecondsSinceEpoch(
          _int(map, 'savedAt'),
          isUtc: true,
        ),
        attempt: Attempt(
          scramble: AttemptCodec.decodeMoves(_string(map, 'scramble')),
          preferences: AttemptPreferences(
            method: AttemptCodec.decodeMethod(_string(map, 'method')),
            scheme: AttemptCodec.decodeScheme(_string(map, 'letterScheme')),
            orientation: AttemptCodec.decodeOrientation(
              _string(map, 'orientation'),
            ),
            setupMoves: setupIndex == null ? null : sets[setupIndex],
          ),
          moves: timedMoves,
          memoStartedAt: _int(map, 'memoStartedAt'),
          executionStartedAt: _intOrNull(map, 'executionStartedAt'),
          endedAt: _int(map, 'endedAt'),
        ),
        outcome: _decodeOutcome(_string(map, 'outcome')),
        note: _string(map, 'note'),
        userCauses: causes,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Solve non coerente: ${error.message}');
    }
  }

  /// Le cause scelte dall'utente: l'elenco `causes` o, nei file scritti prima
  /// che se ne potessero scegliere più d'una, la sola `cause` (nulla o
  /// assente se non ne aveva scelta nessuna).
  static Set<ErrorCause> _decodeCauses(Map<String, Object?> map) {
    if (map.containsKey('causes')) {
      return {
        for (final item in _list(map['causes'], 'causes'))
          if (item is String)
            AttemptCodec.decodeCause(item)
          else
            throw const FormatException('Dato non valido: voce di "causes"'),
      };
    }
    final cause = _stringOrNull(map, 'cause');
    return cause == null ? const {} : {AttemptCodec.decodeCause(cause)};
  }

  static Outcome _decodeOutcome(String name) {
    for (final outcome in Outcome.values) {
      if (outcome.name == name) {
        return outcome;
      }
    }
    throw FormatException('Esito sconosciuto: "$name"', name);
  }

  /// Le mosse con il loro istante scritte in [text], `mossa@istante`
  /// separate da un solo spazio; il testo vuoto non ha mosse.
  static List<TimedMove> _decodeTimedMoves(String text) {
    if (text.isEmpty) {
      return const [];
    }
    return [for (final token in text.split(' ')) _decodeTimedMove(token)];
  }

  static TimedMove _decodeTimedMove(String token) {
    final at = token.indexOf('@');
    final timestamp = at < 0 ? null : int.tryParse(token.substring(at + 1));
    if (timestamp == null) {
      throw FormatException('Mossa con istante non valida: "$token"', token);
    }
    return TimedMove(
      AttemptCodec.decodeMove(token.substring(0, at)),
      timestamp,
    );
  }

  // Lettura dei campi del JSON

  static Map<String, Object?> _object(Object? value, String name) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw FormatException('Dato non valido: "$name" non è un oggetto');
  }

  static List<Object?> _list(Object? value, String name) {
    if (value is List<Object?>) {
      return value;
    }
    throw FormatException('Dato non valido: "$name" non è un elenco');
  }

  /// Le righe dell'elenco [value] unite da un a capo, nel testo dei codec.
  static String _linesText(Object? value, String name) {
    return [
      for (final line in _list(value, name))
        if (line is String)
          line
        else
          throw FormatException('Dato non valido: riga di "$name" non testo'),
    ].join('\n');
  }

  static String _string(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is String) {
      return value;
    }
    throw FormatException('Dato mancante o non valido: "$key"');
  }

  static String? _stringOrNull(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null || value is String) {
      return value as String?;
    }
    throw FormatException('Dato non valido: "$key"');
  }

  static int _int(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is int) {
      return value;
    }
    throw FormatException('Dato mancante o non valido: "$key"');
  }

  static int? _intOrNull(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null || value is int) {
      return value as int?;
    }
    throw FormatException('Dato non valido: "$key"');
  }
}
