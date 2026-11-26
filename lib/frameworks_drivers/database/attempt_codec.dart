import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// I formati con cui un tentativo si scrive nel database: testi corti e
/// stabili, che si leggono anche aprendo il file con uno strumento per SQLite.
///
/// - **Metodo e schema di lettere:** una chiave fissa, `old_pochmann` e
///   `speffz`. Non è il nome mostrato all'utente, che può cambiare con la
///   lingua o con una correzione del testo: una chiave scritta nel database
///   non cambia più. Con un metodo o uno schema nuovo si aggiunge qui la sua
///   chiave.
/// - **Orientazione:** la lettera della faccia del cubo che sta in alto e
///   quella della faccia che sta davanti, separate da un trattino: `U-F` è lo
///   standard (bianco in alto, verde davanti), `D-F` è il giallo in alto con il
///   verde davanti (`z2`). Alto e davanti bastano a riconoscere una delle 24
///   orientazioni, e a differenza delle rotazioni di partenza non dipendono da
///   quale strada più corta si trova per prima.
/// - **Mosse:** la lettera della faccia seguita dal giro, come nella
///   notazione: `R`, `R2`, `R'`. Uno scramble è un testo di mosse separate da
///   uno spazio, per esempio `R U' F2`; senza mosse il testo è vuoto.
/// - **Cause scelte dall'utente:** il nome del valore di [ErrorCause], per
///   esempio `recall` o `parityError`; più cause stanno in un testo solo,
///   separate da una virgola e nell'ordine di [ErrorCause] (`memo,recall`).
///   Una causa nuova si scrive subito, e un nome che il formato non riconosce
///   non si legge.
///
/// Scrivere è sempre possibile per ciò che il formato conosce; leggere un testo
/// che il formato non riconosce lancia un [FormatException], perché un dato
/// rovinato non diventi in silenzio un tentativo diverso da quello salvato.
abstract final class AttemptCodec {
  static const String _oldPochmannKey = 'old_pochmann';
  static const String _speffzKey = 'speffz';

  /// La chiave di [method]. Lancia un [ArgumentError] se il formato non
  /// conosce il metodo.
  static String encodeMethod(Method method) {
    if (identical(method, Method.oldPochmann)) {
      return _oldPochmannKey;
    }
    throw ArgumentError('Metodo non salvabile: ${method.name}');
  }

  /// Il metodo che ha la chiave [text]. Lancia un [FormatException] se
  /// nessun metodo ha quella chiave.
  static Method decodeMethod(String text) => switch (text) {
    _oldPochmannKey => Method.oldPochmann,
    _ => throw FormatException('Metodo sconosciuto: "$text"', text),
  };

  /// La chiave di [scheme]. Lancia un [ArgumentError] se il formato non
  /// conosce lo schema.
  static String encodeScheme(LetterScheme scheme) {
    if (identical(scheme, LetterScheme.speffz)) {
      return _speffzKey;
    }
    throw ArgumentError('Schema di lettere non salvabile: ${scheme.name}');
  }

  /// Lo schema di lettere che ha la chiave [text]. Lancia un
  /// [FormatException] se nessuno schema ha quella chiave.
  static LetterScheme decodeScheme(String text) => switch (text) {
    _speffzKey => LetterScheme.speffz,
    _ => throw FormatException('Schema di lettere sconosciuto: "$text"', text),
  };

  /// Il testo di [orientation]: la faccia del cubo in alto e quella davanti,
  /// per esempio `U-F`.
  static String encodeOrientation(Orientation orientation) =>
      '${orientation.top.letter}-${orientation.front.letter}';

  /// L'orientazione scritta come [text], per esempio `D-F`. Lancia un
  /// [FormatException] se il testo non sono due lettere di faccia separate da
  /// un trattino, o se le due facce sono la stessa o opposte (nessuna
  /// orientazione le ha in alto e davanti).
  static Orientation decodeOrientation(String text) {
    final parts = text.split('-');
    if (parts.length == 2) {
      final top = _faceWithLetter(parts[0]);
      final front = _faceWithLetter(parts[1]);
      if (top != null &&
          front != null &&
          top != front &&
          top != front.opposite) {
        return Orientation.fromTopAndFront(top: top, front: front);
      }
    }
    throw FormatException('Orientazione non valida: "$text"', text);
  }

  /// Il testo di [cause]: il nome del valore, per esempio `wrongSetup`.
  static String encodeCause(ErrorCause cause) => cause.name;

  /// La causa scritta come [text]. Lancia un [FormatException] se il testo non
  /// è il nome di nessuna causa.
  static ErrorCause decodeCause(String text) {
    for (final cause in ErrorCause.values) {
      if (cause.name == text) {
        return cause;
      }
    }
    throw FormatException('Causa sconosciuta: "$text"', text);
  }

  /// Il testo delle [causes] scelte dall'utente: i nomi, nell'ordine di
  /// [ErrorCause] e separati da una virgola, per esempio `memo,recall`. È
  /// `null` se non ce ne sono: così una solve senza cause ha la colonna vuota.
  static String? encodeCauses(Set<ErrorCause> causes) {
    final names = [
      for (final cause in ErrorCause.values)
        if (causes.contains(cause)) encodeCause(cause),
    ];
    return names.isEmpty ? null : names.join(',');
  }

  /// Le cause scritte come [text]: nessuna se è `null` o vuoto, una se è un
  /// nome solo (come lo scrivevano le versioni che lasciavano scegliere una
  /// causa sola). Lancia un [FormatException] se un nome non è quello di
  /// nessuna causa.
  static Set<ErrorCause> decodeCauses(String? text) {
    if (text == null || text.isEmpty) {
      return const {};
    }
    return {for (final name in text.split(',')) decodeCause(name)};
  }

  /// Il testo di [move]: la lettera della faccia e il giro, per esempio `R2`.
  static String encodeMove(Move move) =>
      '${move.face.letter}${move.turn.suffix}';

  /// La mossa scritta come [text]. Lancia un [FormatException] se il testo
  /// non è una lettera di faccia seguita da niente, da `2` o da `'`.
  static Move decodeMove(String text) {
    final face = text.isEmpty ? null : _faceWithLetter(text[0]);
    if (face != null) {
      final suffix = text.substring(1);
      for (final turn in Turn.values) {
        if (turn.suffix == suffix) {
          return Move(face, turn);
        }
      }
    }
    throw FormatException('Mossa non valida: "$text"', text);
  }

  /// Il testo di una sequenza di [moves]: le mosse separate da uno spazio.
  /// Senza mosse è il testo vuoto.
  static String encodeMoves(Iterable<Move> moves) =>
      moves.map(encodeMove).join(' ');

  /// Le mosse scritte in [text], separate da un solo spazio. Il testo vuoto
  /// dà la sequenza vuota. Lancia un [FormatException] se una mossa non è
  /// valida, anche per uno spazio di troppo.
  static List<Move> decodeMoves(String text) {
    if (text.isEmpty) {
      return const [];
    }
    return [for (final token in text.split(' ')) decodeMove(token)];
  }

  /// La faccia che ha la [letter], o `null` se nessuna.
  static Face? _faceWithLetter(String letter) {
    for (final face in Face.values) {
      if (face.letter == letter) {
        return face;
      }
    }
    return null;
  }
}
