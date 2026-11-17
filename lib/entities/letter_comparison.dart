/// Che cosa è successo, in un punto del confronto, tra le lettere dell'utente e
/// quelle attese.
enum LetterEditKind {
  /// L'utente ha fatto proprio la lettera attesa.
  match,

  /// L'utente ha fatto un'altra lettera al posto di quella attesa.
  substitution,

  /// Al posto della lettera attesa c'è un tratto che non si riconosce come
  /// nessun blocco: l'utente ha cominciato la lettera ma non l'ha eseguita come
  /// si deve (per esempio ha sbagliato il setup).
  unrecognized,

  /// Una lettera attesa che l'utente non ha fatto.
  missing,

  /// Una lettera che l'utente ha fatto e non era attesa, o un tratto non
  /// riconosciuto che non corrisponde a nessuna lettera attesa.
  extra,
}

/// Un passo del confronto tra le lettere dell'utente e una memo plausibile.
///
/// Le lettere dell'utente ([observed]) e quelle della memo ([expected]) si
/// contano da 0 nelle rispettive liste: [observedIndex] dice quale lettera
/// dell'utente è coinvolta e [expectedIndex] quale della memo. Una lettera
/// mancante ([LetterEditKind.missing]) non ha lettera dell'utente, e una in
/// più ([LetterEditKind.extra]) non ha lettera attesa. Un tratto non
/// riconosciuto ha il suo posto tra quelli dell'utente, ma nessuna lettera
/// ([observed] è null): se prende il posto di una lettera attesa il passo è
/// [LetterEditKind.unrecognized], altrimenti è una lettera in più.
final class LetterEdit {
  LetterEdit({
    required this.kind,
    this.observed,
    this.expected,
    this.observedIndex,
    this.expectedIndex,
  }) : assert(
         _isConsistent(kind, observed, expected, observedIndex, expectedIndex),
         'I campi del passo non vanno con il suo tipo',
       );

  /// Che cosa è successo.
  final LetterEditKind kind;

  /// La lettera dell'utente, o null se manca (`missing`) o se il suo tratto
  /// non si riconosce (`unrecognized`, o `extra` di un tratto non riconosciuto).
  final String? observed;

  /// La lettera attesa, o null se l'utente ne ha fatta una in più (`extra`).
  final String? expected;

  /// Il posto della lettera dell'utente tra quelle dell'utente, o null per
  /// una lettera mancante.
  final int? observedIndex;

  /// Il posto della lettera attesa nella memo, o null per una lettera in più.
  final int? expectedIndex;

  /// Vero se il passo non è una corrispondenza.
  bool get isDifference => kind != LetterEditKind.match;

  static bool _isConsistent(
    LetterEditKind kind,
    String? observed,
    String? expected,
    int? observedIndex,
    int? expectedIndex,
  ) {
    return switch (kind) {
      LetterEditKind.match =>
        observed != null &&
            observed == expected &&
            observedIndex != null &&
            expectedIndex != null,
      LetterEditKind.substitution =>
        observed != null &&
            expected != null &&
            observed != expected &&
            observedIndex != null &&
            expectedIndex != null,
      LetterEditKind.unrecognized =>
        observed == null &&
            expected != null &&
            observedIndex != null &&
            expectedIndex != null,
      LetterEditKind.missing =>
        observed == null &&
            expected != null &&
            observedIndex == null &&
            expectedIndex != null,
      LetterEditKind.extra =>
        expected == null && observedIndex != null && expectedIndex == null,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is LetterEdit &&
      other.kind == kind &&
      other.observed == observed &&
      other.expected == expected &&
      other.observedIndex == observedIndex &&
      other.expectedIndex == expectedIndex;

  @override
  int get hashCode =>
      Object.hash(kind, observed, expected, observedIndex, expectedIndex);

  @override
  String toString() =>
      'LetterEdit(${kind.name}, observed: $observed, expected: $expected)';
}

/// Il confronto tra le lettere dell'utente e la memo plausibile più vicina.
///
/// La memo plausibile più vicina è quella che richiede meno passi diversi da
/// una corrispondenza ([distance]): è la distanza di edit di Levenshtein, con
/// costo 1 per sostituire, togliere o aggiungere una lettera. Se la distanza
/// è 0 le lettere dell'utente sono proprio una memo plausibile.
final class MemoAlignment {
  /// Crea il confronto dai suoi passi, nell'ordine in cui si succedono.
  MemoAlignment(Iterable<LetterEdit> edits)
    : edits = List<LetterEdit>.unmodifiable(edits);

  /// I passi del confronto, dal primo all'ultimo. Le lettere dell'utente
  /// compaiono nel loro ordine, e così quelle della memo.
  final List<LetterEdit> edits;

  /// La memo plausibile più vicina: le lettere attese, nell'ordine.
  late final List<String> memo = List.unmodifiable([
    for (final edit in edits)
      if (edit.expected != null) edit.expected!,
  ]);

  /// Quanti passi non sono una corrispondenza.
  late final int distance = edits.where((edit) => edit.isDifference).length;

  /// Vero se le lettere dell'utente sono una memo plausibile.
  bool get isExact => distance == 0;

  @override
  String toString() => 'MemoAlignment(distance: $distance, memo: $memo)';
}

/// Una lettera che l'utente ha eseguito, ricavata da un blocco riconosciuto
/// dell'esecuzione, oppure un tratto non riconosciuto che occupa il posto di
/// una lettera.
final class ObservedLetter {
  const ObservedLetter({required this.segmentIndex, this.letter});

  /// Il posto del blocco o del tratto in `SolveAnalysis.segments`.
  final int segmentIndex;

  /// La lettera del blocco, o null se è un tratto non riconosciuto.
  final String? letter;

  /// Vero se è un tratto non riconosciuto e non una lettera.
  bool get isUnrecognized => letter == null;

  @override
  bool operator ==(Object other) =>
      other is ObservedLetter &&
      other.segmentIndex == segmentIndex &&
      other.letter == letter;

  @override
  int get hashCode => Object.hash(segmentIndex, letter);

  @override
  String toString() => 'ObservedLetter(#$segmentIndex, ${letter ?? '?'})';
}

/// Le lettere ricostruite da un'esecuzione, divise tra spigoli e angoli, con i
/// blocchi di parità e i tratti non riconosciuti che non hanno trovato posto.
final class ObservedLetters {
  /// Crea le lettere ricostruite. Le liste si copiano e non si possono
  /// modificare.
  ObservedLetters({
    required Iterable<ObservedLetter> edges,
    required Iterable<ObservedLetter> corners,
    this.parityBlocks = 0,
    Iterable<int> unassigned = const [],
  }) : edges = List<ObservedLetter>.unmodifiable(edges),
       corners = List<ObservedLetter>.unmodifiable(corners),
       unassigned = List<int>.unmodifiable(unassigned);

  /// Le lettere degli spigoli, nell'ordine in cui sono state eseguite.
  final List<ObservedLetter> edges;

  /// Le lettere degli angoli, nell'ordine in cui sono state eseguite.
  final List<ObservedLetter> corners;

  /// Quanti blocchi di parità ci sono.
  final int parityBlocks;

  /// I posti in `SolveAnalysis.segments` dei tratti non riconosciuti che non
  /// sono stati attribuiti né agli spigoli né agli angoli.
  final List<int> unassigned;

  @override
  String toString() =>
      'ObservedLetters(spigoli: $edges, angoli: $corners, '
      'parità: $parityBlocks)';
}

/// Il confronto tra le lettere di un tipo di pezzi (gli spigoli o gli angoli)
/// eseguite dall'utente e la memo plausibile più vicina.
final class MemoComparison {
  /// Crea il confronto: [observed] sono le lettere dell'utente e [alignment]
  /// il loro confronto con la memo. La lista si copia e non si può
  /// modificare.
  MemoComparison({
    required Iterable<ObservedLetter> observed,
    required this.alignment,
  }) : observed = List<ObservedLetter>.unmodifiable(observed) {
    assert(
      alignment.edits.where((edit) => edit.observedIndex != null).length ==
          this.observed.length,
      'Il confronto deve riguardare tutte le lettere osservate',
    );
  }

  /// Le lettere dell'utente, nell'ordine in cui le ha eseguite. Il posto di
  /// una lettera qui è quello che `LetterEdit.observedIndex` indica.
  final List<ObservedLetter> observed;

  /// Il confronto con la memo plausibile più vicina.
  final MemoAlignment alignment;

  /// La memo plausibile più vicina.
  List<String> get expected => alignment.memo;

  /// Quanti passi non sono una corrispondenza.
  int get distance => alignment.distance;

  /// Vero se le lettere dell'utente sono una memo plausibile.
  bool get isExact => alignment.isExact;

  @override
  String toString() => 'MemoComparison(distance: $distance, $expected)';
}

/// Il confronto delle lettere di una solve con quelle che servivano: spigoli,
/// angoli e parità.
final class LetterComparison {
  /// Crea il confronto. [unassigned] si copia e non si può modificare.
  LetterComparison({
    required this.edges,
    required this.corners,
    required this.parityExpected,
    required this.parityPerformed,
    Iterable<int> unassigned = const [],
  }) : unassigned = List<int>.unmodifiable(unassigned);

  /// Gli spigoli.
  final MemoComparison edges;

  /// Gli angoli.
  final MemoComparison corners;

  /// Vero se il piano ha bisogno dell'algoritmo di parità.
  final bool parityExpected;

  /// Quanti blocchi di parità l'utente ha eseguito.
  final int parityPerformed;

  /// I posti in `SolveAnalysis.segments` dei tratti non riconosciuti che non
  /// sono stati attribuiti né agli spigoli né agli angoli: per esempio le
  /// mosse in più dopo l'ultima lettera, o un tentativo di parità non
  /// riuscito tra gli spigoli e gli angoli.
  final List<int> unassigned;

  /// Vero se la parità c'è quando serve e non c'è quando non serve. Conta i
  /// blocchi di parità e non guarda dove sono: il posto, che deve essere in
  /// mezzo alle due esecuzioni, lo controlla il classificatore delle cause.
  bool get parityCorrect => parityPerformed == (parityExpected ? 1 : 0);

  /// Vero se le lettere degli spigoli e degli angoli sono due memo plausibili
  /// e la parità è quella giusta. I tratti di [unassigned] non contano.
  bool get isExact => edges.isExact && corners.isExact && parityCorrect;

  @override
  String toString() =>
      'LetterComparison(spigoli: ${edges.distance}, angoli: '
      '${corners.distance}, parità: ${parityCorrect ? 'ok' : 'no'})';
}
