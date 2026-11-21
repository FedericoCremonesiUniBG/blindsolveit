import 'dart:math';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';

/// Il verso dell'esercizio sulle associazioni.
enum AssociationDirection {
  /// Si vede la coppia di lettere e si deve ricordare la parola.
  pairToWord,

  /// Si vede la parola e si deve ricordare la coppia di lettere.
  wordToPair,
}

/// Una domanda dell'esercizio sulle associazioni: la coppia con la sua
/// parola.
///
/// Nel verso dalla coppia alla parola la domanda ha una sola coppia. Nel verso
/// dalla parola alla coppia la domanda è la parola e le [pairs] sono tutte le
/// coppie che la hanno (di solito una; più d'una se l'utente ha dato la stessa
/// parola a coppie diverse): una qualsiasi è una risposta giusta.
final class AssociationQuestion {
  /// Crea una domanda. [pairs] non può essere vuota.
  AssociationQuestion({
    required this.direction,
    required this.word,
    required List<LetterPair> pairs,
  }) : pairs = List<LetterPair>.unmodifiable(pairs) {
    if (pairs.isEmpty) {
      throw ArgumentError('Una domanda ha almeno una coppia');
    }
  }

  /// Il verso della domanda.
  final AssociationDirection direction;

  /// La parola: la risposta (dalla coppia alla parola) o la domanda (dalla
  /// parola alla coppia).
  final String word;

  /// Le coppie della parola, nell'ordine della tabella. Una sola nel verso
  /// dalla coppia alla parola.
  final List<LetterPair> pairs;

  /// La prima coppia, quella della domanda nel verso dalla coppia alla parola.
  LetterPair get pair => pairs.first;

  /// Le domande possibili con le [associations] nel [direction]: una per ogni
  /// coppia compilata (dalla coppia alla parola) o una per ogni parola
  /// diversa (dalla parola alla coppia, così una parola data a più coppie non
  /// viene chiesta più spesso delle altre). Nell'ordine della tabella; vuota
  /// se non c'è nessuna associazione.
  static List<AssociationQuestion> of(
    WordAssociations associations,
    AssociationDirection direction,
  ) {
    final filled = associations.filledPairs;
    switch (direction) {
      case AssociationDirection.pairToWord:
        return [
          for (final pair in filled)
            AssociationQuestion(
              direction: direction,
              word: associations.wordOf(pair)!,
              pairs: [pair],
            ),
        ];
      case AssociationDirection.wordToPair:
        final byWord = <String, List<LetterPair>>{};
        for (final pair in filled) {
          byWord.putIfAbsent(associations.wordOf(pair)!, () => []).add(pair);
        }
        return [
          for (final entry in byWord.entries)
            AssociationQuestion(
              direction: direction,
              word: entry.key,
              pairs: entry.value,
            ),
        ];
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! AssociationQuestion ||
        other.direction != direction ||
        other.word != word ||
        other.pairs.length != pairs.length) {
      return false;
    }
    for (var i = 0; i < pairs.length; i++) {
      if (other.pairs[i] != pairs[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(direction, word, Object.hashAll(pairs));

  @override
  String toString() => 'AssociationQuestion(${direction.name}, $word, $pairs)';
}

/// L'esercizio sulle associazioni tra coppie di lettere e parole, in uno dei
/// due versi.
///
/// L'utente vede la coppia (o la parola), ci pensa, tocca "Mostrare" e vede la
/// risposta; poi si valuta da solo, "Giusto" o "Sbagliato" (l'app non può
/// controllare una risposta data a mente). La valutazione si conta e porta
/// alla domanda seguente. Si chiedono solo le coppie compilate; la domanda
/// seguente è diversa dalla precedente se ce n'è un'altra. I contatori valgono
/// per questo esercizio e non si salvano.
///
/// L'esercizio lavora sulle associazioni che gli sono date alla creazione: non
/// usa il cubo, il database né il tempo, e non ha flussi da chiudere.
class WordAssociationExercise {
  /// Crea l'esercizio sulle [associations] nel [direction] e sceglie la prima
  /// domanda. Con [nextInt] (da 0 escluso il massimo) si sceglie tra le
  /// domande possibili: senza, a caso.
  WordAssociationExercise(
    this._associations, {
    required this.direction,
    int Function(int max)? nextInt,
  }) : _nextInt = nextInt ?? Random().nextInt {
    _advance();
  }

  /// Il verso dell'esercizio.
  final AssociationDirection direction;

  final WordAssociations _associations;
  final int Function(int max) _nextInt;

  AssociationQuestion? _question;
  bool _revealed = false;
  int _correct = 0;
  int _answered = 0;

  /// La domanda in corso, o null se non c'è nessuna associazione compilata.
  AssociationQuestion? get question => _question;

  /// Vero se l'utente ha chiesto di vedere la risposta della domanda in corso.
  bool get isRevealed => _revealed;

  /// Le risposte giuste dell'esercizio.
  int get correct => _correct;

  /// Le domande chiuse nell'esercizio.
  int get answered => _answered;

  /// Mostra la risposta della domanda in corso. Dà vero se ha cambiato
  /// qualcosa: falso se non c'è una domanda o la risposta si vedeva già.
  bool reveal() {
    if (_question == null || _revealed) {
      return false;
    }
    _revealed = true;
    return true;
  }

  /// L'utente dice di aver risposto giusto. Conta la risposta e passa alla
  /// domanda seguente. Dà vero se ha contato: falso se la risposta non è
  /// ancora mostrata (non ci si può valutare senza averla vista).
  bool markRight() => _close(right: true);

  /// L'utente dice di aver risposto sbagliato. Come [markRight], ma la
  /// risposta non conta tra le giuste.
  bool markWrong() => _close(right: false);

  bool _close({required bool right}) {
    if (_question == null || !_revealed) {
      return false;
    }
    _answered++;
    if (right) {
      _correct++;
    }
    _advance();
    return true;
  }

  /// Sceglie la domanda seguente, diversa dalla precedente se ce n'è
  /// un'altra, e ne nasconde la risposta.
  void _advance() {
    final candidates = AssociationQuestion.of(_associations, direction);
    if (candidates.length > 1) {
      candidates.removeWhere((question) => question == _question);
    }
    _revealed = false;
    _question = candidates.isEmpty
        ? null
        : candidates[_nextInt(candidates.length)];
  }
}
