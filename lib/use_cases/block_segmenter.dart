import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';

/// Un blocco di Old Pochmann da cercare nelle mosse dell'esecuzione: le sue
/// mosse nella forma del cubo e che cosa rappresenta.
final class BlockPattern {
  const BlockPattern({
    required this.kind,
    required this.moves,
    this.letter,
    this.variant = 0,
    this.isShortcut = false,
    this.setupLength = 0,
    this.undoLength = 0,
  }) : assert(setupLength >= 0, 'Il setup ha un numero negativo di mosse'),
       assert(undoLength >= 0, "L'annullamento ha un numero negativo di mosse");

  /// Se è un blocco di spigoli, di angoli o la parità.
  final BlockKind kind;

  /// La lettera dello schema, o null per la parità.
  final String? letter;

  /// Il posto dell'algoritmo tra le alternative (scorciatoie, parità).
  final int variant;

  /// Vero se è una scorciatoia.
  final bool isShortcut;

  /// Le mosse del blocco nella forma del cubo, come le dà `MoveSequence`:
  /// setup, algoritmo e annullamento del setup, senza semplificazioni.
  final List<Move> moves;

  /// Quante delle prime [moves] sono il setup. Zero per le scorciatoie e per
  /// la parità, che non ne hanno.
  final int setupLength;

  /// Quante delle ultime [moves] sono l'annullamento del setup.
  final int undoLength;

  /// Quante [moves] sono l'algoritmo, tra il setup e il suo annullamento.
  /// Setup e annullamento insieme non superano mai le [moves].
  int get algorithmLength => moves.length - setupLength - undoLength;
}

/// Divide le mosse osservate dell'esecuzione in blocchi di Old Pochmann e in
/// tratti che non lo sono.
///
/// Il cubo comunica solo quarti di giro e l'utente può cancellare le mosse
/// che si annullano tra due blocchi di fila: `R U R' U R U2 R'` seguita da
/// `R D R'` si esegue come `R U R' U R U2 D R'`. Per questo non basta cercare
/// le sequenze dei blocchi una dopo l'altra: si confronta la forma canonica
/// (come in `MoveEquivalence`), in cui le mosse di uno stesso asse si
/// sommano, e le cancellazioni si trattano come calcolo esatto.
///
/// Il calcolo usa il fatto che le mosse del cubo, con le facce opposte che si
/// scambiano, formano un prodotto libero: una parola ha una sola forma
/// normale, e dividere per un blocco da sinistra dà esattamente ciò che resta
/// dopo quel blocco, anche se la sua coda si è cancellata con l'inizio del
/// blocco seguente. Se le mosse sono una sequenza di blocchi, la ricerca la
/// trova per intero. Altrimenti, con un errore in mezzo, le sillabe che non si
/// spiegano restano in un tratto non riconosciuto e il resto viene comunque
/// diviso.
final class BlockSegmenter {
  /// Crea il segmentatore dei [patterns]. [maxCancelled] è il numero massimo
  /// di sillabe (gruppi di mosse sullo stesso asse) di un blocco che possono
  /// non comparire perché si cancellano con il blocco vicino: con 8 le
  /// cancellazioni degli esempi e dei test non fanno mai fallire il
  /// riconoscimento; un numero più basso lo rende più severo.
  BlockSegmenter(Iterable<BlockPattern> patterns, {this.maxCancelled = 8})
    : assert(maxCancelled >= 0, 'Le sillabe cancellate non sono negative'),
      _candidates = _sortedCandidates(patterns);

  /// Quante sillabe di un blocco possono cancellarsi con il blocco vicino.
  final int maxCancelled;

  /// I blocchi cercati, dal più lungo: in parità di costo vince il primo.
  final List<_Candidate> _candidates;

  /// Divide [observed], le mosse dell'esecuzione nella forma del cubo, in
  /// tratti uno dopo l'altro: ognuno è un [RecognizedBlock] o un
  /// [UnrecognizedStretch]. Coprono tutte le mosse, ognuno per i posti da
  /// `start` a `end`. La lista è vuota se non ci sono mosse.
  ///
  /// Ogni mossa conta come un posto, anche un mezzo giro (il cubo comunica
  /// invece due quarti di giro).
  ///
  /// Una mossa che sta in due blocchi vicini, perché si è cancellata nel loro
  /// punto di contatto, si assegna a uno dei due: il confine può spostarsi di
  /// una o due mosse.
  ///
  /// Un blocco accanto a un tratto non riconosciuto resta riconosciuto solo
  /// se ha tutte le mosse della sua sequenza: se ne mancano non si può dire
  /// se sia la cancellazione o l'errore, e il blocco entra nel tratto.
  List<ExecutionSegment> segment(Iterable<Move> observed) {
    final turns = [
      for (final move in observed) _Turn(move.face.index, move.turn.quarters),
    ];
    if (turns.isEmpty) {
      return const [];
    }
    final word = _normalForm(turns);
    if (word.isEmpty) {
      // Le mosse si annullano tutte: non c'è nessun blocco da riconoscere.
      return [UnrecognizedStretch(start: 0, end: turns.length)];
    }
    final plan =
        _Search(_candidates, maxCancelled, allowSkip: false).plan(word) ??
        _Search(_candidates, maxCancelled, allowSkip: true).plan(word);
    if (plan == null) {
      return [UnrecognizedStretch(start: 0, end: turns.length)];
    }
    final steps = _stepsOf(plan);
    final cuts = _findCuts(turns, [for (final step in steps) step.turns]);
    if (cuts == null || cuts.last != turns.length) {
      return [UnrecognizedStretch(start: 0, end: turns.length)];
    }
    return _segmentsOf(steps, cuts);
  }

  /// I passi del piano, in ordine: un blocco per ogni blocco scelto, e un
  /// tratto per ogni gruppo di sillabe saltate di fila.
  List<_Step> _stepsOf(_Plan plan) {
    final steps = <_Step>[];
    var skipped = <int>[];
    for (var node = plan; node.next != null; node = node.next!) {
      if (node.candidate < 0) {
        skipped.add(node.syllable);
        continue;
      }
      if (skipped.isNotEmpty) {
        steps.add(_Step.stretch(skipped));
        skipped = <int>[];
      }
      steps.add(_Step.block(_candidates[node.candidate]));
    }
    if (skipped.isNotEmpty) {
      steps.add(_Step.stretch(skipped));
    }
    return steps;
  }

  /// I tratti dell'esecuzione, dai [steps] e dai loro [cuts]: i posti dove
  /// ogni passo finisce, con 0 davanti.
  List<ExecutionSegment> _segmentsOf(List<_Step> steps, List<int> cuts) {
    final segments = <ExecutionSegment>[];
    for (var i = 0; i < steps.length; i++) {
      final start = cuts[i];
      final end = cuts[i + 1];
      if (start == end) {
        continue;
      }
      final candidate = steps[i].candidate;
      final nextToStretch =
          (i > 0 && steps[i - 1].candidate == null) ||
          (i + 1 < steps.length && steps[i + 1].candidate == null);
      // Accanto a un tratto non riconosciuto il blocco deve essere intero.
      final isWhole = candidate != null && end - start == candidate.reported;
      if (candidate == null || (nextToStretch && !isWhole)) {
        final last = segments.isEmpty ? null : segments.last;
        if (last is UnrecognizedStretch) {
          segments[segments.length - 1] = UnrecognizedStretch(
            start: last.start,
            end: end,
          );
        } else {
          segments.add(UnrecognizedStretch(start: start, end: end));
        }
        continue;
      }
      final pattern = candidate.pattern;
      segments.add(
        RecognizedBlock(
          start: start,
          end: end,
          kind: pattern.kind,
          letter: pattern.letter,
          variant: pattern.variant,
          isShortcut: pattern.isShortcut,
        ),
      );
    }
    return segments;
  }

  static List<_Candidate> _sortedCandidates(Iterable<BlockPattern> patterns) {
    final candidates = [for (final pattern in patterns) _Candidate(pattern)];
    // List.sort non è stabile: a parità di lunghezza si tiene l'ordine dato.
    final order = [for (var i = 0; i < candidates.length; i++) i]
      ..sort((a, b) {
        final byLength = candidates[b].word.length.compareTo(
          candidates[a].word.length,
        );
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    return List<_Candidate>.unmodifiable([
      for (final index in order) candidates[index],
    ]);
  }
}

/// Un giro di una faccia, come la forma normale lo vede: l'indice della
/// faccia (U, R, F, D, L, B) e i quarti di giro orari, da 1 a 3.
final class _Turn {
  const _Turn(this.face, this.quarters);

  final int face;
  final int quarters;

  /// Quante mosse comunica il cubo per questo giro: due per un mezzo giro.
  int get reported => quarters == 2 ? 2 : 1;
}

/// Un blocco cercato, con la sua forma normale.
final class _Candidate {
  _Candidate(this.pattern)
    : turns = [
        for (final move in pattern.moves)
          _Turn(move.face.index, move.turn.quarters),
      ] {
    word = _normalForm(turns);
    reported = turns.fold(0, (sum, turn) => sum + turn.reported);
  }

  final BlockPattern pattern;

  /// Le mosse del blocco come giri.
  final List<_Turn> turns;

  /// La forma normale del blocco: una sillaba per ogni gruppo di mosse
  /// sullo stesso asse.
  late final List<int> word;

  /// Quante mosse comunica il cubo se il blocco è eseguito per intero.
  late final int reported;
}

/// Un passo del piano: un blocco riconosciuto oppure un tratto da saltare.
final class _Step {
  const _Step._(this.candidate, this.turns);

  factory _Step.block(_Candidate candidate) =>
      _Step._(candidate, candidate.turns);

  factory _Step.stretch(List<int> syllables) =>
      _Step._(null, _turnsOf(syllables));

  /// Il blocco, o null se il passo è un tratto non riconosciuto.
  final _Candidate? candidate;

  /// Le mosse del passo: quelle del blocco, o quelle delle sillabe saltate.
  final List<_Turn> turns;
}

/// Il piano di divisione: una lista collegata dal primo passo, con il costo
/// (le sillabe saltate) di tutto ciò che segue.
final class _Plan {
  const _Plan(this.cost, this.candidate, this.syllable, this.next);

  /// Le sillabe saltate in tutto il piano da questo passo in poi.
  final int cost;

  /// Il blocco scelto, o -1 se il passo salta una sillaba.
  final int candidate;

  /// La sillaba saltata, se [candidate] è -1.
  final int syllable;

  /// Il passo seguente, o null alla fine.
  final _Plan? next;
}

/// La ricerca del piano che divide una parola in blocchi.
///
/// Prova ogni blocco: la parola è `B·F`, dove B è il blocco e F ciò che
/// resta, quindi `F = B⁻¹·W`. Se non si può dividere per nessun blocco e
/// [allowSkip] è vero, salta la prima sillaba (ha costo 1) e continua.
final class _Search {
  _Search(this.candidates, this.maxCancelled, {required this.allowSkip});

  final List<_Candidate> candidates;
  final int maxCancelled;
  final bool allowSkip;

  /// Il piano migliore per ogni parola già incontrata (null se non c'è).
  final _best = <String, _Plan?>{};

  /// Le parole in corso di esame, per non girare in tondo.
  final _active = <String>{};

  static const _done = _Plan(0, -1, 0, null);

  /// Il piano di costo minimo che divide [word], o null se non c'è.
  _Plan? plan(List<int> word) {
    if (word.isEmpty) {
      return _done;
    }
    final key = String.fromCharCodes(word);
    if (_best.containsKey(key)) {
      return _best[key];
    }
    if (!_active.add(key)) {
      return null;
    }
    _Plan? best;
    for (var c = 0; c < candidates.length; c++) {
      final block = candidates[c].word;
      final (rest, matched) = _divide(block, word);
      // Il blocco deve comparire quasi per intero, e deve toccare la parola.
      if (matched == 0 || block.length - matched > maxCancelled) {
        continue;
      }
      if (rest.length > word.length + 2 * maxCancelled) {
        continue;
      }
      final tail = plan(rest);
      if (tail == null) {
        continue;
      }
      if (best == null || tail.cost < best.cost) {
        best = _Plan(tail.cost, c, 0, tail);
        if (tail.cost == 0) {
          break;
        }
      }
    }
    if (allowSkip && (best == null || best.cost > 0)) {
      final tail = plan(word.sublist(1));
      if (tail != null && (best == null || tail.cost + 1 < best.cost)) {
        best = _Plan(tail.cost + 1, -1, word.first, tail);
      }
    }
    _active.remove(key);
    _best[key] = best;
    return best;
  }
}

// La forma normale usa un intero per ogni sillaba: l'asse (0 per U e D, 1 per
// R e L, 2 per F e B), i quarti di giro della faccia U, R o F e quelli della
// faccia opposta, tutti modulo 4.

int _syllable(int axis, int first, int second) =>
    axis * 16 + first * 4 + second;

int _axisOf(int syllable) => syllable ~/ 16;

int _firstOf(int syllable) => syllable ~/ 4 % 4;

int _secondOf(int syllable) => syllable % 4;

/// La sillaba che annulla [syllable].
int _inverseOf(int syllable) => _syllable(
  _axisOf(syllable),
  (4 - _firstOf(syllable)) % 4,
  (4 - _secondOf(syllable)) % 4,
);

/// Aggiunge il giro [turn] in fondo a [word], che è una forma normale: le
/// mosse dello stesso asse della sillaba finale si sommano, e se si annullano
/// la sillaba sparisce.
void _push(List<int> word, _Turn turn) {
  final axis = turn.face % 3;
  var first = 0;
  var second = 0;
  if (word.isNotEmpty && _axisOf(word.last) == axis) {
    final top = word.removeLast();
    first = _firstOf(top);
    second = _secondOf(top);
  }
  if (turn.face < 3) {
    first = (first + turn.quarters) % 4;
  } else {
    second = (second + turn.quarters) % 4;
  }
  if (first != 0 || second != 0) {
    word.add(_syllable(axis, first, second));
  }
}

/// La forma normale di [turns].
List<int> _normalForm(Iterable<_Turn> turns) {
  final word = <int>[];
  for (final turn in turns) {
    _push(word, turn);
  }
  return word;
}

/// I giri delle [syllables]: per ognuna prima la faccia U, R o F e poi la
/// sua opposta.
List<_Turn> _turnsOf(List<int> syllables) {
  return [
    for (final syllable in syllables) ...[
      if (_firstOf(syllable) != 0) _Turn(_axisOf(syllable), _firstOf(syllable)),
      if (_secondOf(syllable) != 0)
        _Turn(_axisOf(syllable) + 3, _secondOf(syllable)),
    ],
  ];
}

/// Divide [word] per [block] da sinistra: calcola `block⁻¹·word`.
///
/// Dà il resto e quante sillabe di [block] si sono annullate per intero con
/// le prime di [word]. Se una sillaba si annulla solo in parte (la coda del
/// blocco si è cancellata con ciò che segue), nel resto resta la differenza.
/// Le sillabe del blocco che non si annullano ricompaiono, invertite, davanti
/// al resto: se sono dovute a una cancellazione, le annulla il blocco
/// seguente.
(List<int>, int) _divide(List<int> block, List<int> word) {
  var b = 0;
  var w = 0;
  while (b < block.length && w < word.length) {
    final own = block[b];
    final other = word[w];
    if (_axisOf(own) != _axisOf(other)) {
      break;
    }
    final first = (_firstOf(other) - _firstOf(own)) % 4;
    final second = (_secondOf(other) - _secondOf(own)) % 4;
    if (first != 0 || second != 0) {
      return (
        [
          for (var i = block.length - 1; i > b; i--) _inverseOf(block[i]),
          _syllable(_axisOf(own), first, second),
          ...word.sublist(w + 1),
        ],
        b,
      );
    }
    b++;
    w++;
  }
  return (
    [
      for (var i = block.length - 1; i >= b; i--) _inverseOf(block[i]),
      ...word.sublist(w),
    ],
    b,
  );
}

/// I posti, tra le mosse osservate, dove finisce ogni passo, con 0 davanti:
/// il passo `k` va da `cuts[k]` a `cuts[k + 1]`. Null se non si trovano.
///
/// [literals] sono le mosse di ogni passo. Dopo i passi `0..k` il cubo deve
/// essere nella forma normale del loro prodotto, ma se l'ultima parte del
/// passo si è cancellata con il passo seguente la forma normale delle mosse
/// osservate arriva solo a un prefisso del passo. Per questo, dal più lungo,
/// si provano i prefissi (anche a metà di un mezzo giro) fino a trovare il
/// posto in cui la forma normale delle mosse osservate coincide. Tra più
/// posti uguali si prende il più vicino a quello atteso, senza superarlo.
List<int>? _findCuts(List<_Turn> observed, List<List<_Turn>> literals) {
  // I posti in cui la forma normale delle mosse osservate è una data parola.
  final places = <String, List<int>>{
    '': [0],
  };
  final stack = <int>[];
  for (var place = 1; place <= observed.length; place++) {
    _push(stack, observed[place - 1]);
    places.putIfAbsent(String.fromCharCodes(stack), () => []).add(place);
  }
  final cuts = [0];
  final product = <int>[];
  for (var k = 0; k < literals.length; k++) {
    final literal = literals[k];
    final isLast = k == literals.length - 1;
    final whole = literal.fold(0, (sum, turn) => sum + turn.reported);
    int? cut;
    for (final (prefix, reported) in _prefixes(literal)) {
      final word = List<int>.of(product);
      for (final turn in prefix) {
        _push(word, turn);
      }
      final found = places[String.fromCharCodes(word)];
      if (found == null) {
        continue;
      }
      // L'ultimo passo, intero, arriva alla fine delle mosse osservate.
      final mustEnd = isLast && reported == whole;
      final expected = cuts.last + reported;
      int? best;
      int? first;
      for (final place in found) {
        if (place < cuts.last || (mustEnd && place != observed.length)) {
          continue;
        }
        first ??= place;
        if (place <= expected) {
          best = place;
        }
      }
      if (first == null) {
        continue;
      }
      cut = best ?? first;
      break;
    }
    if (cut == null) {
      return null;
    }
    cuts.add(cut);
    for (final turn in literal) {
      _push(product, turn);
    }
  }
  return cuts;
}

/// I prefissi di [literal] con quante mosse comunicano, dal più lungo. Un
/// mezzo giro può essere tagliato a metà: resta un quarto di giro, orario o
/// antiorario.
List<(List<_Turn>, int)> _prefixes(List<_Turn> literal) {
  final options = <(List<_Turn>, int)>[];
  for (var length = literal.length; length >= 0; length--) {
    final before = literal.sublist(0, length);
    final reported = before.fold(0, (sum, turn) => sum + turn.reported);
    options.add((before, reported));
    if (length < literal.length && literal[length].quarters == 2) {
      final face = literal[length].face;
      options.add(([...before, _Turn(face, 1)], reported + 1));
      options.add(([...before, _Turn(face, 3)], reported + 1));
    }
  }
  // List.sort non è stabile: a parità di mosse si tiene l'ordine di
  // costruzione, con i prefissi interi prima dei tagli a metà.
  final order = [for (var i = 0; i < options.length; i++) i]
    ..sort((a, b) {
      final byReported = options[b].$2.compareTo(options[a].$2);
      return byReported != 0 ? byReported : a.compareTo(b);
    });
  return [for (final index in order) options[index]];
}
