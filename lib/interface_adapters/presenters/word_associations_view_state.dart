import 'package:blindsolveit/entities/letter_pair.dart';

/// Tutto ciò che la sezione delle associazioni mostra: a che punto è la scelta
/// della coppia di lettere, la parola che la coppia ha già e quante coppie
/// sono compilate.
///
/// La coppia si sceglie in quattro passi: la faccia della prima lettera, la
/// prima lettera, la faccia della seconda lettera, la seconda lettera. Un passo
/// non fatto è null.
final class WordAssociationsViewState {
  const WordAssociationsViewState({
    required this.firstFace,
    required this.firstLetter,
    required this.secondFace,
    required this.secondLetter,
    required this.pair,
    required this.word,
    required this.filledCount,
  });

  /// La faccia scelta per la prima lettera.
  final LetterFace? firstFace;

  /// La prima lettera, una di quelle di [firstFace].
  final String? firstLetter;

  /// La faccia scelta per la seconda lettera.
  final LetterFace? secondFace;

  /// La seconda lettera, una di quelle di [secondFace].
  final String? secondLetter;

  /// La coppia scelta, o null finché le due lettere non sono tutte e due
  /// scelte.
  final LetterPair? pair;

  /// La parola che la [pair] ha adesso; vuota se la coppia non è compilata o
  /// non c'è una coppia.
  final String word;

  /// Quante coppie hanno una parola, su [LetterPair.count].
  final int filledCount;

  /// Vero se almeno una faccia è scelta, cioè se c'è una scelta da annullare.
  bool get hasSelection => firstFace != null || secondFace != null;
}
