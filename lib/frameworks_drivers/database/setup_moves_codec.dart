import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';

/// Il formato con cui le setup moves e gli algoritmi si scrivono nel database:
/// un testo con una riga per voce, che si legge anche aprendo il file con uno
/// strumento per SQLite e si può scrivere a mano.
///
/// Ogni riga è `etichetta: mosse`, con le mosse in notazione (anche vuote: il
/// setup di una lettera che sta già nel bersaglio è `edge_setup D:`):
///
/// - `edge_setup D: ...` e `corner_setup V: ...`: il setup di una lettera;
/// - `edge_shortcut A: ...`: una scorciatoia della lettera, una riga per
///   variante, nell'ordine (la prima è quella predefinita);
/// - `edge_algorithm: ...` e `corner_algorithm: ...`: gli algoritmi di
///   scambio, uno solo per tipo di pezzo;
/// - `parity: ...`: un algoritmo di parità, una riga per algoritmo, nell'ordine
///   (il primo è il predefinito).
///
/// Le lettere sono quelle di Speffz, lo schema con cui le tabelle sono
/// salvate. In lettura le righe vuote, gli spazi in più e il ritorno a capo
/// di Windows sono ignorati; il resto lancia un [FormatException], perché un
/// dato rovinato non diventi in silenzio un insieme di setup diverso da quello
/// salvato: una riga senza i due punti, un'etichetta sconosciuta, una lettera
/// che non è di Speffz, una notazione non valida, un setup o un algoritmo di
/// scambio ripetuto, e i dati senza algoritmi di scambio o di parità.
abstract final class SetupMovesCodec {
  /// Il testo di [data]: una riga per ogni voce, nell'ordine di
  /// `SetupMovesData.entries`, separate da un a capo.
  static String encode(SetupMovesData data) {
    return [
      for (final entry in data.entries)
        _line(_label(entry), data.algorithmOf(entry)!),
    ].join('\n');
  }

  /// I dati scritti in [text].
  ///
  /// Lancia un [FormatException] se il testo non rispetta il formato (vedi
  /// sopra).
  static SetupMovesData decode(String text) {
    final edgeSetups = <String, SetupAlgorithm>{};
    final cornerSetups = <String, SetupAlgorithm>{};
    final edgeShortcuts = <String, List<SetupAlgorithm>>{};
    final parity = <SetupAlgorithm>[];
    SetupAlgorithm? edgeAlgorithm;
    SetupAlgorithm? cornerAlgorithm;
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty) {
        continue;
      }
      final colon = line.indexOf(':');
      if (colon < 0) {
        throw FormatException('Riga senza i due punti: "${line.trim()}"', text);
      }
      final label = line.substring(0, colon).trim().split(RegExp(r'\s+'));
      final algorithm = SetupAlgorithm.parse(line.substring(colon + 1));
      switch (label) {
        case ['edge_setup', final letter]:
          _put(edgeSetups, letter, algorithm, text);
        case ['corner_setup', final letter]:
          _put(cornerSetups, letter, algorithm, text);
        case ['edge_shortcut', final letter]:
          _checkLetter(letter, text);
          (edgeShortcuts[letter] ??= []).add(algorithm);
        case ['edge_algorithm']:
          if (edgeAlgorithm != null) {
            throw FormatException('Riga ripetuta: edge_algorithm', text);
          }
          edgeAlgorithm = algorithm;
        case ['corner_algorithm']:
          if (cornerAlgorithm != null) {
            throw FormatException('Riga ripetuta: corner_algorithm', text);
          }
          cornerAlgorithm = algorithm;
        case ['parity']:
          parity.add(algorithm);
        default:
          throw FormatException('Voce sconosciuta: "${label.join(' ')}"', text);
      }
    }
    if (edgeAlgorithm == null || cornerAlgorithm == null || parity.isEmpty) {
      throw FormatException(
        'Mancano gli algoritmi di scambio o di parità',
        text,
      );
    }
    return SetupMovesData(
      edgeSetups: edgeSetups,
      cornerSetups: cornerSetups,
      edgeShortcuts: edgeShortcuts,
      edgeAlgorithm: edgeAlgorithm,
      cornerAlgorithm: cornerAlgorithm,
      parityAlgorithms: parity,
    );
  }

  /// L'etichetta della riga di [entry].
  static String _label(SetupMovesEntry entry) => switch (entry.kind) {
    SetupMovesKind.edgeSetup => 'edge_setup ${entry.letter}',
    SetupMovesKind.cornerSetup => 'corner_setup ${entry.letter}',
    SetupMovesKind.edgeShortcut => 'edge_shortcut ${entry.letter}',
    SetupMovesKind.edgeAlgorithm => 'edge_algorithm',
    SetupMovesKind.cornerAlgorithm => 'corner_algorithm',
    SetupMovesKind.parityAlgorithm => 'parity',
  };

  /// La riga con l'[label] e le mosse di [algorithm], senza spazio finale se
  /// le mosse sono vuote.
  static String _line(String label, SetupAlgorithm algorithm) {
    final notation = algorithm.toString();
    return notation.isEmpty ? '$label:' : '$label: $notation';
  }

  /// Mette [algorithm] nella tabella [table] alla [letter]; lancia
  /// [FormatException] se la lettera non è di Speffz o c'è già.
  static void _put(
    Map<String, SetupAlgorithm> table,
    String letter,
    SetupAlgorithm algorithm,
    String text,
  ) {
    _checkLetter(letter, text);
    if (table.containsKey(letter)) {
      throw FormatException('Lettera ripetuta: "$letter"', text);
    }
    table[letter] = algorithm;
  }

  /// Lancia [FormatException] se la [letter] non è una lettera di Speffz.
  static void _checkLetter(String letter, String text) {
    if (!LetterScheme.speffz.letters.contains(letter)) {
      throw FormatException('Lettera non di Speffz: "$letter"', text);
    }
  }
}
