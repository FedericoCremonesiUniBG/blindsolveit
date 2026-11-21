import 'package:blindsolveit/entities/letter_scheme.dart';

/// Una delle sei facce con cui lo schema Speffz raggruppa le lettere: quattro
/// lettere consecutive per faccia, nell'ordine U, L, F, R, B, D.
///
/// Serve a scegliere una lettera in due passi (prima la faccia, poi una delle
/// sue quattro lettere), perché le 24 lettere in un solo elenco sono troppe da
/// scorrere. Le lettere sono sempre quelle di Speffz, qualunque schema
/// l'utente usi per i pezzi.
enum LetterFace {
  up('ABCD'),
  left('EFGH'),
  front('IJKL'),
  right('MNOP'),
  back('QRST'),
  down('UVWX');

  const LetterFace(this._letters);

  final String _letters;

  /// Le quattro lettere della faccia, nell'ordine di Speffz.
  List<String> get letters => _letters.split('');

  /// La faccia che ha la [letter]. Lancia un [ArgumentError] se non è una
  /// lettera di Speffz.
  static LetterFace of(String letter) {
    if (letter.length == 1) {
      for (final face in values) {
        if (face._letters.contains(letter)) {
          return face;
        }
      }
    }
    throw ArgumentError.value(letter, 'letter', 'Non è una lettera di Speffz');
  }
}

/// Una coppia ordinata di lettere di Speffz, come `WF`: la prima e la
/// seconda lettera.
///
/// È la chiave delle associazioni con le parole: la coppia `WF` può valere
/// "Wi-Fi" e la coppia `EF` "Elefante". Le coppie sono ordinate (`WF` e `FW`
/// sono diverse) e può esserci la stessa lettera due volte (`AA`): in tutto
/// 24 per 24, cioè [count]. La coppia è di lettere e non di pezzi, quindi
/// vale allo stesso modo per gli spigoli e per gli angoli.
final class LetterPair {
  /// Crea la coppia dalla [first] e dalla [second] lettera. Lancia un
  /// [ArgumentError] se una delle due non è una lettera di Speffz.
  LetterPair(this.first, this.second) {
    for (final letter in [first, second]) {
      if (!LetterScheme.speffz.letters.contains(letter)) {
        throw ArgumentError.value(
          letter,
          'letter',
          'Non è una lettera di Speffz',
        );
      }
    }
  }

  /// La coppia scritta come [text], di due lettere di Speffz maiuscole
  /// senza spazi (per esempio `WF`). Lancia un [FormatException] se il testo
  /// è altro.
  factory LetterPair.parse(String text) {
    if (text.length != 2 ||
        !LetterScheme.speffz.letters.contains(text[0]) ||
        !LetterScheme.speffz.letters.contains(text[1])) {
      throw FormatException(
        'Non è una coppia di lettere di Speffz: "$text"',
        text,
      );
    }
    return LetterPair(text[0], text[1]);
  }

  /// Quante sono le coppie: 24 per 24.
  static const int count = 576;

  /// Tutte le coppie, per prima lettera e poi per seconda, nell'ordine di
  /// Speffz (`AA`, `AB`, ..., `AX`, `BA`, ..., `XX`).
  static final List<LetterPair> all = List<LetterPair>.unmodifiable([
    for (final first in LetterScheme.speffz.letters)
      for (final second in LetterScheme.speffz.letters)
        LetterPair(first, second),
  ]);

  /// La prima lettera.
  final String first;

  /// La seconda lettera.
  final String second;

  /// La faccia della prima lettera.
  LetterFace get firstFace => LetterFace.of(first);

  /// La faccia della seconda lettera.
  LetterFace get secondFace => LetterFace.of(second);

  @override
  bool operator ==(Object other) =>
      other is LetterPair && other.first == first && other.second == second;

  @override
  int get hashCode => Object.hash(first, second);

  /// Le due lettere una dopo l'altra, come `WF`.
  @override
  String toString() => '$first$second';
}
