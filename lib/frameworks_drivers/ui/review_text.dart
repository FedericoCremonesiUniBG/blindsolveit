import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/review_move_group.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

// I testi che la revisione mette negli appunti: lo scramble e le mosse
// eseguite, ogni blocco con le sue parti, ogni sezione delle lettere e la solve
// intera. Sono righe di testo semplici, da incollare in un messaggio o in una
// chat per condividere la solve. Le mosse si scrivono come nella schermata:
// due quarti di giro uguali e di fila sono un mezzo giro.

/// Il nome di un blocco, con la scorciatoia e la variante della parità: per
/// esempio "Spigoli: B", "Angoli: C (scorciatoia)" o "Parità (variante 2)".
String reviewBlockTitle(ReviewBlock block) {
  final kind = block.kind;
  final base = switch (kind) {
    BlockKind.edge => AppStrings.reviewBlockEdge(block.letter),
    BlockKind.corner => AppStrings.reviewBlockCorner(block.letter),
    BlockKind.parity => AppStrings.reviewBlockParity,
    null => AppStrings.reviewBlockUnrecognized,
  };
  final notes = [
    if (block.isShortcut) AppStrings.reviewBlockShortcut,
    if (kind == BlockKind.parity) AppStrings.reviewBlockVariant(block.variant),
  ];
  return notes.isEmpty ? base : '$base (${notes.join(', ')})';
}

/// Le notazioni delle mosse, separate da uno spazio, con due quarti di giro
/// uguali e di fila scritti come un mezzo giro (`L2` e non `L' L'`).
String _notations(List<ReviewMove> moves) =>
    groupHalfTurns(moves).map((group) => group.notation).join(' ');

/// Tutte le mosse eseguite, in fila.
String reviewMovesText(SolveReviewState review) => _notations(review.moves);

/// Un blocco: il suo nome e una riga per ognuna delle sue parti (setup,
/// algoritmo, undo del setup) con le mosse. Un blocco senza parti, come un
/// tratto non riconosciuto, ha sotto il nome una riga sola con tutte le mosse.
String reviewBlockText(SolveReviewState review, ReviewBlock block) {
  final title = reviewBlockTitle(block);
  if (block.parts.isEmpty) {
    final moves = review.moves.sublist(block.firstMove, block.endMove);
    return '$title\n${_notations(moves)}';
  }
  return [
    title,
    for (final part in block.parts)
      AppStrings.reviewShareLine(
        AppStrings.reviewPart(part.part),
        _notations(review.moves.sublist(part.firstMove, part.endMove)),
      ),
  ].join('\n');
}

/// Una sezione delle lettere: il titolo e una riga per lettera, come la scrive
/// la schermata. Senza lettere c'è la riga "Nessuna lettera".
String reviewLetterSectionText(String title, List<ReviewLetter> letters) {
  return [
    title,
    if (letters.isEmpty) AppStrings.reviewLettersNone,
    for (final letter in letters)
      AppStrings.reviewLetter(letter.kind, letter.expected, letter.observed),
  ].join('\n');
}

/// La sezione della parità: il titolo e se serviva e quante volte è stata
/// eseguita.
String reviewParityText(ReviewLetters letters) {
  return [
    AppStrings.reviewLettersParity,
    AppStrings.reviewParityStatus(
      expected: letters.parityExpected,
      performed: letters.parityPerformed,
    ),
  ].join('\n');
}

/// Le lettere e la parità, nell'ordine della schermata: spigoli, parità,
/// angoli, ognuno con il suo titolo.
String reviewLettersText(ReviewLetters letters) {
  return [
    AppStrings.reviewLettersTitle,
    reviewLetterSectionText(AppStrings.reviewLettersEdges, letters.edges),
    reviewParityText(letters),
    reviewLetterSectionText(AppStrings.reviewLettersCorners, letters.corners),
  ].join('\n\n');
}

/// La solve intera: scramble, orientamento, esito, tempi e mosse eseguite,
/// poi ogni blocco con le sue parti e infine le lettere e la parità. Le parti
/// che la solve non ha (lo scramble di una solve vecchia, i blocchi e le
/// lettere senza analisi) mancano. Se l'analisi usa le setup moves attuali e
/// non quelle del tentativo, dopo l'orientamento c'è una riga che lo dice.
String reviewSolveText(SolveReviewState review) {
  final result = review.result;
  final official = result.officialTime;
  final letters = review.letters;
  final header = [
    if (review.scramble.isNotEmpty)
      AppStrings.reviewShareLine(
        AppStrings.reviewScrambleTitle,
        review.scramble,
      ),
    AppStrings.reviewShareLine(
      AppStrings.reviewShareOrientation,
      orientationLabel(review.orientation),
    ),
    if (review.setupMoves == ReviewSetupMoves.current)
      AppStrings.reviewShareLine(
        AppStrings.reviewShareSetupMoves,
        AppStrings.reviewShareSetupMovesCurrent,
      ),
    AppStrings.reviewShareLine(
      AppStrings.reviewShareOutcome,
      AppStrings.historyTitle(
        result.outcome,
        official == null ? null : formatAttemptTime(official),
      ),
    ),
    AppStrings.reviewShareLine(
      AppStrings.reviewShareTimes,
      AppStrings.historyTimes(
        formatAttemptTime(result.memoTime),
        formatAttemptTime(result.executionTime),
        formatAttemptTime(result.totalTime),
      ),
    ),
    if (review.moves.isNotEmpty)
      AppStrings.reviewShareLine(
        AppStrings.reviewShareMoves,
        reviewMovesText(review),
      ),
  ].join('\n');
  return [
    header,
    for (final block in review.blocks) reviewBlockText(review, block),
    if (letters != null) reviewLettersText(letters),
  ].join('\n\n');
}
