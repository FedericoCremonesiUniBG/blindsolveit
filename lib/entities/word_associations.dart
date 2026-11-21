import 'package:blindsolveit/entities/letter_pair.dart';

/// Le associazioni tra le coppie di lettere e le parole che l'utente usa per
/// ricordarle: la coppia `WF` può valere "Wi-Fi", la coppia `EF` "Elefante".
///
/// Su 576 coppie possibili l'utente ne compila quelle che vuole: non ce ne
/// sono di predefinite, e una coppia senza parola è semplicemente mancante.
/// Le parole sono testo libero (anche più parole, trattini e accenti) di al
/// più [maxWordLength] caratteri, scritte con gli spazi in testa e in coda
/// tolti e gli spazi interni ridotti a uno; due coppie possono avere la
/// stessa parola. I dati non cambiano mai: ogni modifica ne dà di nuovi.
final class WordAssociations {
  /// Crea le associazioni dalle [words] date, per coppia.
  ///
  /// Lancia un [ArgumentError] se una parola è vuota, non è nella forma
  /// scritta sopra (vedi [normalize]) o è più lunga di [maxWordLength]. Le
  /// [words] date sono copiate: cambiarle dopo non cambia le associazioni.
  WordAssociations([Map<LetterPair, String> words = const {}])
    : _words = Map<LetterPair, String>.unmodifiable({
        for (final MapEntry(:key, :value) in words.entries)
          key: _checked(value),
      });

  /// Nessuna coppia compilata.
  static final WordAssociations empty = WordAssociations();

  /// Il numero massimo di caratteri di una parola.
  static const int maxWordLength = 40;

  final Map<LetterPair, String> _words;

  /// Il [text] nella forma con cui una parola si salva: senza gli spazi in
  /// testa e in coda, con ogni gruppo di spazi o di a capo interno ridotto a
  /// uno spazio solo. Un testo di soli spazi dà la stringa vuota.
  static String normalize(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String _checked(String word) {
    if (word.isEmpty || normalize(word) != word) {
      throw ArgumentError.value(
        word,
        'word',
        'La parola è vuota o non è nella forma normale',
      );
    }
    if (word.length > maxWordLength) {
      throw ArgumentError.value(
        word,
        'word',
        'La parola supera $maxWordLength caratteri',
      );
    }
    return word;
  }

  /// La parola della [pair], o null se la coppia non è compilata.
  String? wordOf(LetterPair pair) => _words[pair];

  /// Vero se la [pair] ha una parola.
  bool isFilled(LetterPair pair) => _words.containsKey(pair);

  /// Quante coppie hanno una parola.
  int get filledCount => _words.length;

  /// Quante coppie non ne hanno ancora una.
  int get missingCount => LetterPair.count - _words.length;

  /// Le coppie compilate, nell'ordine di [LetterPair.all].
  List<LetterPair> get filledPairs => [
    for (final pair in LetterPair.all)
      if (_words.containsKey(pair)) pair,
  ];

  /// Le stesse associazioni con la [word] per la [pair]: la parola che c'era
  /// è sostituita. La [word] si scrive nella forma normale (vedi
  /// [normalize]); se resta vuota la coppia perde la sua parola, come con
  /// [removed]. Lancia un [ArgumentError] se la parola è più lunga di
  /// [maxWordLength].
  WordAssociations replaced(LetterPair pair, String word) {
    final normal = normalize(word);
    if (normal.isEmpty) {
      return removed(pair);
    }
    return WordAssociations({..._words, pair: normal});
  }

  /// Le stesse associazioni senza la parola della [pair]. Se la coppia non
  /// era compilata non cambia niente.
  WordAssociations removed(LetterPair pair) {
    if (!_words.containsKey(pair)) {
      return this;
    }
    return WordAssociations({..._words}..remove(pair));
  }

  @override
  bool operator ==(Object other) {
    if (other is! WordAssociations || other._words.length != _words.length) {
      return false;
    }
    for (final MapEntry(:key, :value) in _words.entries) {
      if (other._words[key] != value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered([
    for (final entry in _words.entries) Object.hash(entry.key, entry.value),
  ]);

  @override
  String toString() => 'WordAssociations($filledCount su ${LetterPair.count})';
}
