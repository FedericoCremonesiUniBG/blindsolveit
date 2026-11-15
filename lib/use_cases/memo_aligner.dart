import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Confronta le lettere fatte da un utente con tutte le memo plausibili di uno
/// stato e trova la più vicina.
///
/// La distanza è quella di edit di Levenshtein, calcolata con l'algoritmo di
/// Wagner-Fischer: un passo costa 1 se sostituisce una lettera con un'altra,
/// se ne toglie una dell'utente o se ne aggiunge una attesa, e 0 se le due
/// lettere sono uguali. Con una sola memo da confrontare l'algoritmo riempie
/// una tabella con una riga per ogni lettera della memo e una colonna per ogni
/// lettera dell'utente: la cella `(t, i)` è la distanza tra le prime `t`
/// lettere della memo e le prime `i` dell'utente, e si ricava dalle tre celle
/// vicine (sopra, a sinistra e in diagonale).
///
/// Le memo plausibili sono molte, fino a miliardi, ma si somigliano: hanno
/// tutte lo stesso numero di lettere e due memo che a un certo punto hanno la
/// stessa configurazione (stessi pezzi a posto e stesso buffer) hanno da lì le
/// stesse continuazioni. Per questo qui non si confrontano le memo una per
/// una: si percorre il grafo dei loro punti ([MemoTrace]), un livello per ogni
/// lettera, e per ogni punto si tiene la sua riga della tabella. Un punto che
/// si raggiunge da più strade tiene la riga migliore. Il risultato è lo stesso
/// che si avrebbe con la tabella di ogni memo e il minimo tra tutte, con un
/// lavoro che dipende dal numero di punti (qualche migliaio, nel caso
/// peggiore di tutti gli spigoli capovolti circa venticinquemila) e non da
/// quello delle memo.
///
/// Le lettere dell'utente possono avere dei buchi: un `null` è un tratto
/// della solve che non si riconosce come nessuna lettera. Non è mai uguale a
/// una lettera, quindi conta come una sostituzione, ma il passo si segna
/// come [LetterEditKind.unrecognized].
///
/// Quando due confronti hanno lo stesso costo si sceglie, per ogni cella, la
/// corrispondenza o la sostituzione prima della lettera mancante e questa
/// prima della lettera in più; così due lettere scambiate sono due
/// sostituzioni e non una lettera in più e una mancante. A parità tra punti
/// diversi vince quello che si incontra per primo, in ordine di lettera.
final class MemoAligner {
  const MemoAligner();

  /// Il confronto tra le lettere [observed] dell'utente e la memo plausibile
  /// più vicina tra quelle che partono da [start].
  ///
  /// [start] è il punto di partenza di `SolutionPlanner.edgeTrace` o di
  /// `SolutionPlanner.cornerTrace`. Se è già finito (cubo a posto) la memo è
  /// vuota e ogni lettera dell'utente è in più.
  MemoAlignment align(MemoTrace start, List<String?> observed) {
    final width = observed.length + 1;
    final first = _Node(start, 0, width);
    first.cost[0] = 0;
    var layer = <String, _Node>{start.key: first};
    _Node? best;
    while (layer.isNotEmpty) {
      final next = <String, _Node>{};
      for (final node in layer.values) {
        _addExtras(node, observed.length);
        final letters = node.trace.nextLetters;
        if (letters.isEmpty) {
          if (best == null || node.cost.last < best.cost.last) {
            best = node;
          }
          continue;
        }
        for (final letter in letters) {
          final trace = node.trace.after(letter);
          final child = next.putIfAbsent(
            trace.key,
            () => _Node(trace, node.depth + 1, width),
          );
          _advance(node, child, letter, observed);
        }
      }
      layer = next;
    }
    final end = best;
    if (end == null) {
      throw StateError('Nessuna memo plausibile: il percorso non finisce mai');
    }
    return MemoAlignment(_editsOf(end, observed));
  }

  /// Aggiunge alla riga di [node] le lettere in più dell'utente: dopo la
  /// cella `i` si può andare alla `i + 1` pagando 1, perché la lettera `i` non
  /// è attesa. Si fa quando tutte le celle del punto sono già arrivate dal
  /// livello prima.
  void _addExtras(_Node node, int count) {
    for (var i = 0; i < count; i++) {
      final value = node.cost[i] + 1;
      if (node.cost[i] < _infinity && value < node.cost[i + 1]) {
        node.cost[i + 1] = value;
        node.back[i + 1] = _Back(node, i, LetterEditKind.extra, null);
      }
    }
  }

  /// Fa la lettera [letter] dal punto [from] al punto [to] e riempie la riga
  /// di [to]: per ogni cella di [from], la lettera attesa o si abbina alla
  /// lettera dell'utente di quel posto (diagonale) o è mancante (stesso posto,
  /// un livello più in là).
  void _advance(_Node from, _Node to, String letter, List<String?> observed) {
    for (var i = 0; i < from.cost.length; i++) {
      final here = from.cost[i];
      if (here >= _infinity) {
        continue;
      }
      if (i < observed.length) {
        final seen = observed[i];
        final kind = seen == letter
            ? LetterEditKind.match
            : seen == null
            ? LetterEditKind.unrecognized
            : LetterEditKind.substitution;
        final value = kind == LetterEditKind.match ? here : here + 1;
        if (value < to.cost[i + 1]) {
          to.cost[i + 1] = value;
          to.back[i + 1] = _Back(from, i, kind, letter);
        }
      }
      if (here + 1 < to.cost[i]) {
        to.cost[i] = here + 1;
        to.back[i] = _Back(from, i, LetterEditKind.missing, letter);
      }
    }
  }

  /// I passi del confronto migliore, dal primo all'ultimo: si risale dalla
  /// cella in fondo a destra del punto finale fino alla partenza, seguendo per
  /// ogni cella il passo con cui ci si è arrivati.
  List<LetterEdit> _editsOf(_Node end, List<String?> observed) {
    final reversed = <LetterEdit>[];
    var node = end;
    var index = observed.length;
    while (true) {
      final back = node.back[index];
      if (back == null) {
        break;
      }
      reversed.add(_editOf(back, observed));
      node = back.node;
      index = back.index;
    }
    return reversed.reversed.toList();
  }

  /// Il passo descritto da [back], che comincia nel punto `back.node` con
  /// `back.index` lettere dell'utente già considerate.
  LetterEdit _editOf(_Back back, List<String?> observed) {
    final expectedIndex = back.node.depth;
    return switch (back.kind) {
      LetterEditKind.match => LetterEdit(
        kind: LetterEditKind.match,
        observed: back.expected,
        expected: back.expected,
        observedIndex: back.index,
        expectedIndex: expectedIndex,
      ),
      LetterEditKind.substitution => LetterEdit(
        kind: LetterEditKind.substitution,
        observed: observed[back.index],
        expected: back.expected,
        observedIndex: back.index,
        expectedIndex: expectedIndex,
      ),
      LetterEditKind.unrecognized => LetterEdit(
        kind: LetterEditKind.unrecognized,
        expected: back.expected,
        observedIndex: back.index,
        expectedIndex: expectedIndex,
      ),
      LetterEditKind.missing => LetterEdit(
        kind: LetterEditKind.missing,
        expected: back.expected,
        expectedIndex: expectedIndex,
      ),
      LetterEditKind.extra => LetterEdit(
        kind: LetterEditKind.extra,
        observed: observed[back.index],
        observedIndex: back.index,
      ),
    };
  }

  /// Un costo più grande di qualsiasi distanza possibile.
  static const _infinity = 1 << 30;
}

/// Un punto del grafo delle memo con la sua riga della tabella.
class _Node {
  _Node(this.trace, this.depth, int width)
    : cost = List<int>.filled(width, MemoAligner._infinity),
      back = List<_Back?>.filled(width, null);

  /// Il punto del percorso delle memo.
  final MemoTrace trace;

  /// Quante lettere della memo sono state fatte per arrivarci.
  final int depth;

  /// La riga: `cost[i]` è la distanza minima tra le lettere fatte per arrivare
  /// qui e le prime `i` lettere dell'utente.
  final List<int> cost;

  /// Per ogni cella, il passo con cui si è arrivati al costo migliore; null
  /// solo per la cella di partenza.
  final List<_Back?> back;
}

/// Il passo con cui si è arrivati a una cella: la cella di partenza (il punto
/// [node] con [index] lettere dell'utente già considerate), il tipo di passo
/// e la lettera attesa, se il passo ne usa una.
class _Back {
  const _Back(this.node, this.index, this.kind, this.expected);

  final _Node node;
  final int index;
  final LetterEditKind kind;
  final String? expected;
}
