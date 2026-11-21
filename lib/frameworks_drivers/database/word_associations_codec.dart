import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';

/// Il formato con cui le associazioni tra coppie di lettere e parole si
/// scrivono nel database: un testo con una riga per coppia compilata, che si
/// legge anche aprendo il file con uno strumento per SQLite e si può
/// scrivere a mano.
///
/// Ogni riga è `coppia: parola`, per esempio `WF: Wi-Fi`. La coppia sono due
/// lettere di Speffz maiuscole, e la parola è tutto ciò che segue i primi
/// due punti (può avere altri due punti). Le righe sono nell'ordine di
/// `LetterPair.all`, e le coppie senza parola non hanno riga.
///
/// In lettura le righe vuote, gli spazi in più e il ritorno a capo di Windows
/// sono ignorati; il resto lancia un [FormatException], perché un dato
/// rovinato non diventi in silenzio un insieme di associazioni diverso da
/// quello salvato: una riga senza i due punti, una coppia che non è di due
/// lettere di Speffz, una parola vuota o più lunga di
/// `WordAssociations.maxWordLength`, e una coppia ripetuta.
abstract final class WordAssociationsCodec {
  /// Il testo di [associations]: una riga per ogni coppia compilata,
  /// separate da un a capo. Senza coppie compilate è il testo vuoto.
  static String encode(WordAssociations associations) {
    return [
      for (final pair in associations.filledPairs)
        '$pair: ${associations.wordOf(pair)}',
    ].join('\n');
  }

  /// Le associazioni scritte in [text].
  ///
  /// Lancia un [FormatException] se il testo non rispetta il formato (vedi
  /// sopra).
  static WordAssociations decode(String text) {
    final words = <LetterPair, String>{};
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty) {
        continue;
      }
      final colon = line.indexOf(':');
      if (colon < 0) {
        throw FormatException('Riga senza i due punti: "${line.trim()}"', text);
      }
      final pair = LetterPair.parse(line.substring(0, colon).trim());
      final word = WordAssociations.normalize(line.substring(colon + 1));
      if (word.isEmpty) {
        throw FormatException('Parola mancante per la coppia "$pair"', text);
      }
      if (word.length > WordAssociations.maxWordLength) {
        throw FormatException('Parola troppo lunga: coppia "$pair"', text);
      }
      if (words.containsKey(pair)) {
        throw FormatException('Coppia ripetuta: "$pair"', text);
      }
      words[pair] = word;
    }
    return WordAssociations(words);
  }
}
