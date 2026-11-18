import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Le lettere della memo messe a confronto con quelle eseguite, e la parità,
/// in tre sezioni con il loro titolo: gli spigoli, la parità e gli angoli.
///
/// Una lettera che non corrisponde è in evidenza, come la parità se non è
/// andata come doveva. Toccare una lettera di cui c'è il blocco, o la parità
/// se è stata eseguita, porta la riproduzione al suo inizio, con [onShow]. Con
/// tutte le lettere e la parità giuste c'è una riga che lo dice. Ogni sezione
/// ha un'icona che la copia negli appunti.
class ReviewLettersView extends StatelessWidget {
  const ReviewLettersView({required this.letters, this.onShow, super.key});

  final ReviewLetters letters;

  /// Chiamata con la prima mossa di un blocco quando si tocca la sua lettera.
  final ValueChanged<int>? onShow;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.reviewLettersTitle, style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.small),
        if (letters.isExact) ...[
          const Text(AppStrings.reviewLettersAllRight),
          const SizedBox(height: AppSpacing.small),
        ],
        _LetterList(
          title: AppStrings.reviewLettersEdges,
          prefix: 'review-edge',
          letters: letters.edges,
          onShow: onShow,
        ),
        _ParitySection(letters: letters, onShow: onShow),
        _LetterList(
          title: AppStrings.reviewLettersCorners,
          prefix: 'review-corner',
          letters: letters.corners,
          onShow: onShow,
        ),
      ],
    );
  }
}

/// Il titolo di una sezione delle lettere, con l'icona che la copia.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.copyKey,
    required this.textOf,
  });

  final String title;

  /// La chiave dell'icona di copia.
  final ValueKey<String> copyKey;

  /// Dà il testo che l'icona copia.
  final String Function() textOf;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        CopyButton(
          key: copyKey,
          tooltip: AppStrings.reviewCopySection,
          textOf: textOf,
        ),
      ],
    );
  }
}

/// La sezione della parità, con il suo titolo: se serviva e quante volte è
/// stata eseguita. Se è stata eseguita, toccarla porta la riproduzione alla
/// sua prima mossa.
class _ParitySection extends StatelessWidget {
  const _ParitySection({required this.letters, required this.onShow});

  final ReviewLetters letters;
  final ValueChanged<int>? onShow;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final correct = letters.parityCorrect;
    final firstMove = letters.parityFirstMove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: AppStrings.reviewLettersParity,
          copyKey: const ValueKey('review-copy-parity'),
          textOf: () => reviewParityText(letters),
        ),
        ListTile(
          key: const ValueKey('review-parity'),
          dense: true,
          leading: Icon(
            correct ? Icons.check : Icons.close,
            color: correct ? null : colors.error,
          ),
          title: Text(
            AppStrings.reviewParityStatus(
              expected: letters.parityExpected,
              performed: letters.parityPerformed,
            ),
            style: correct
                ? null
                : TextStyle(color: colors.error, fontWeight: FontWeight.bold),
          ),
          onTap: firstMove == null || onShow == null
              ? null
              : () => onShow!(firstMove),
        ),
      ],
    );
  }
}

/// Le lettere di un tipo di pezzo, una per riga.
class _LetterList extends StatelessWidget {
  const _LetterList({
    required this.title,
    required this.prefix,
    required this.letters,
    required this.onShow,
  });

  final String title;

  /// L'inizio della chiave di ogni riga, seguito dal posto della lettera.
  final String prefix;

  final List<ReviewLetter> letters;
  final ValueChanged<int>? onShow;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: title,
          copyKey: ValueKey('$prefix-copy'),
          textOf: () => reviewLetterSectionText(title, letters),
        ),
        if (letters.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.small),
            child: Text(AppStrings.reviewLettersNone),
          ),
        for (var index = 0; index < letters.length; index++)
          _letterTile(letters[index], index, colors),
      ],
    );
  }

  Widget _letterTile(ReviewLetter letter, int index, ColorScheme colors) {
    final firstMove = letter.firstMove;
    final isDifference = letter.isDifference;
    return ListTile(
      key: ValueKey('$prefix-$index'),
      dense: true,
      leading: Icon(
        isDifference ? Icons.close : Icons.check,
        color: isDifference ? colors.error : null,
      ),
      title: Text(
        AppStrings.reviewLetter(letter.kind, letter.expected, letter.observed),
        style: isDifference
            ? TextStyle(color: colors.error, fontWeight: FontWeight.bold)
            : null,
      ),
      onTap: firstMove == null || onShow == null
          ? null
          : () => onShow!(firstMove),
    );
  }
}

/// L'esito spiegato: per un successo la riga che lo dice, per un +2 le mosse
/// in più o la mossa che manca, per un DNF le cause possibili con il punto in
/// cui si verificano.
///
/// Le cause sono possibilità compatibili con le mosse eseguite, non certezze:
/// la schermata lo dice sopra l'elenco. Toccare una causa che ha delle mosse
/// porta la riproduzione alla sua prima mossa, con [onShow]. Se nessuna causa
/// nota spiega il DNF, la schermata lo dice e rimanda alle mosse.
class ReviewDiagnosisView extends StatelessWidget {
  const ReviewDiagnosisView({
    required this.review,
    this.onShow,
    this.header,
    super.key,
  });

  final SolveReviewState review;

  /// Un widget da mettere subito sotto il titolo, prima delle cause: la
  /// schermata ci mette la scelta della causa dell'utente.
  final Widget? header;

  /// Chiamata con la prima mossa di un punto d'errore quando si tocca la sua
  /// causa.
  final ValueChanged<int>? onShow;

  @override
  Widget build(BuildContext context) {
    final children = _children();
    final header = this.header;
    if (children.isEmpty && header == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.reviewDiagnosisTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        if (header != null) ...[
          header,
          const SizedBox(height: AppSpacing.small),
        ],
        ...children,
      ],
    );
  }

  List<Widget> _children() {
    return switch (review.result.outcome) {
      Outcome.success => const [Text(AppStrings.reviewSuccessNoErrors)],
      Outcome.plusTwo => _plusTwoChildren(),
      Outcome.dnf => _hypothesisChildren(),
    };
  }

  List<Widget> _plusTwoChildren() {
    final evidence = review.plusTwo;
    if (evidence == null) {
      return const [];
    }
    final text = switch (evidence.kind) {
      PlusTwoKind.extraMoves => AppStrings.reviewPlusTwoExtra(
        evidence.endMove - evidence.firstMove,
      ),
      PlusTwoKind.missingMove => AppStrings.reviewPlusTwoMissing(
        '${evidence.userCorrection.symbol}'
        '${evidence.userCorrection.turn.suffix}',
      ),
    };
    return [Text(text, key: const ValueKey('review-plus-two'))];
  }

  List<Widget> _hypothesisChildren() {
    if (!review.isExplained) {
      return const [Text(AppStrings.reviewUnexplained)];
    }
    if (review.hypotheses.isEmpty) {
      return const [];
    }
    return [
      const Text(AppStrings.reviewHypothesesHint),
      const SizedBox(height: AppSpacing.small),
      for (var index = 0; index < review.hypotheses.length; index++)
        _hypothesisTile(review.hypotheses[index], index),
    ];
  }

  Widget _hypothesisTile(ErrorHypothesis hypothesis, int index) {
    final point = hypothesis.point;
    final hasMoves = point.moveCount > 0;
    final hint = AppStrings.reviewCauseHint(hypothesis.cause);
    final where = hasMoves
        ? '${AppStrings.reviewPoint(point)}, '
              '${AppStrings.reviewMoveRange(point.firstMove, point.endMove)}'
        : AppStrings.reviewPoint(point);
    return Card(
      key: ValueKey('review-hypothesis-$index'),
      child: ListTile(
        title: Text(AppStrings.reviewCause(hypothesis.cause)),
        subtitle: Text('$hint\n$where'),
        onTap: !hasMoves || onShow == null
            ? null
            : () => onShow!(point.firstMove),
      ),
    );
  }
}
