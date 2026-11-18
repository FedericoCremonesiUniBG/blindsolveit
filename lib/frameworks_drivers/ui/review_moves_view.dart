import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/review_move_group.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Le mosse dell'esecuzione divise per blocco: per ogni blocco il suo nome (per
/// esempio "Spigoli: B"), quando comincia e quanto dura, e le sue mosse una
/// dopo l'altra, divise in setup, algoritmo e undo del setup quando il blocco
/// è riconosciuto. Le mosse nei punti d'errore sono in evidenza, e un blocco
/// che ne contiene una porta un'icona di avviso. Un tratto non riconosciuto ha
/// tutta la scheda in rosso.
///
/// Le schede sono compatte, perché una solve ne ha anche venti: titolo e tempi
/// su una riga, ogni parte su una riga con il suo nome davanti. Due quarti di
/// giro uguali e di fila si leggono come un mezzo giro (`L2`).
///
/// Toccare un blocco porta la riproduzione al suo inizio, toccare una mossa
/// subito dopo quella mossa. Il blocco e la mossa dove la riproduzione si trova
/// sono segnati. Senza analisi (e quindi senza blocchi) le mosse stanno tutte
/// in un gruppo solo. Un'icona copia negli appunti tutte le mosse e una per
/// blocco copia quel blocco, anche quando non è riconosciuto.
class ReviewMovesView extends StatelessWidget {
  const ReviewMovesView({
    required this.review,
    required this.player,
    super.key,
  });

  final SolveReviewState review;
  final ReplayPlayer player;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.reviewMovesTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            CopyButton(
              key: const ValueKey('review-copy-moves'),
              tooltip: AppStrings.reviewCopyMoves,
              textOf: () => reviewMovesText(review),
            ),
          ],
        ),
        const Text(AppStrings.reviewMovesHint),
        const SizedBox(height: AppSpacing.small),
        ListenableBuilder(
          listenable: player,
          builder: (context, child) {
            // L'ultima mossa mostrata: -1 prima della prima.
            final shown = player.position - 1;
            if (review.blocks.isEmpty) {
              return _MoveWrap(
                moves: review.moves,
                shown: shown,
                onTap: (group) => player.goTo(group.lastIndex + 1),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final block in review.blocks)
                  _BlockCard(
                    block: block,
                    moves: review.moves.sublist(block.firstMove, block.endMove),
                    textOf: () => reviewBlockText(review, block),
                    shown: shown,
                    onTapBlock: () => player.goTo(block.firstMove),
                    onTapMove: (group) => player.goTo(group.lastIndex + 1),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Un blocco: nome e tempi su una riga, poi le sue mosse, queste divise nelle
/// sue parti. Un tratto non riconosciuto ha lo sfondo di errore.
class _BlockCard extends StatelessWidget {
  const _BlockCard({
    required this.block,
    required this.moves,
    required this.textOf,
    required this.shown,
    required this.onTapBlock,
    required this.onTapMove,
  });

  final ReviewBlock block;

  /// Le mosse del blocco, da [ReviewBlock.firstMove] a [ReviewBlock.endMove].
  final List<ReviewMove> moves;

  /// Il testo che l'icona del blocco copia negli appunti.
  final String Function() textOf;

  final int shown;
  final VoidCallback onTapBlock;
  final ValueChanged<ReviewMoveGroup> onTapMove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUnrecognized = block.kind == null;
    final isCurrent = shown >= block.firstMove && shown < block.endMove;
    return Card(
      key: ValueKey('review-block-${block.index}'),
      margin: const EdgeInsets.symmetric(vertical: 2),
      color: isUnrecognized
          ? colors.errorContainer
          : (isCurrent ? colors.secondaryContainer : null),
      // Il blocco della riproduzione si vede anche quando è già rosso.
      shape: isUnrecognized && isCurrent
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colors.primary, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.small,
          vertical: 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _BlockTitle(block: block, onTap: onTapBlock),
                ),
                CopyButton(
                  key: ValueKey('review-copy-block-${block.index}'),
                  tooltip: AppStrings.reviewCopySection,
                  textOf: textOf,
                ),
              ],
            ),
            if (block.parts.isEmpty)
              _MoveWrap(
                moves: moves,
                shown: shown,
                onTap: onTapMove,
                onErrorCard: isUnrecognized,
              )
            else
              for (final part in block.parts)
                _MoveWrap(
                  key: ValueKey('review-part-${block.index}-${part.part.name}'),
                  label: AppStrings.reviewPart(part.part),
                  moves: moves.sublist(
                    part.firstMove - block.firstMove,
                    part.endMove - block.firstMove,
                  ),
                  shown: shown,
                  onTap: onTapMove,
                ),
          ],
        ),
      ),
    );
  }
}

/// Il titolo di un blocco, da toccare: nome e, sulla stessa riga se c'è
/// posto, quando comincia e quanto dura, e l'avviso se contiene un errore
/// possibile.
class _BlockTitle extends StatelessWidget {
  const _BlockTitle({required this.block, required this.onTap});

  final ReviewBlock block;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final color = block.kind == null ? colors.onErrorContainer : null;
    return InkWell(
      key: ValueKey('review-block-title-${block.index}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.small / 2),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: AppSpacing.small,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    reviewBlockTitle(block),
                    style: textTheme.titleSmall?.copyWith(color: color),
                  ),
                  Text(
                    AppStrings.reviewBlockTiming(
                      formatAttemptTime(block.start, decimals: 1),
                      formatAttemptTime(block.duration, decimals: 1),
                    ),
                    style: textTheme.bodySmall?.copyWith(color: color),
                  ),
                ],
              ),
            ),
            if (block.hasError)
              Icon(
                Icons.warning_amber,
                color: colors.error,
                semanticLabel: AppStrings.reviewBlockHasError,
              ),
          ],
        ),
      ),
    );
  }
}

/// Le mosse in fila, che vanno a capo, con davanti il nome della parte se c'è:
/// quelle nei punti d'errore in evidenza, l'ultima mostrata dalla
/// riproduzione con un bordo. Due quarti di giro uguali e di fila sono una
/// mossa sola, un mezzo giro.
///
/// In una scheda rossa ([onErrorCard]) le mosse in evidenza hanno lo sfondo di
/// errore pieno, perché quello chiaro si confonderebbe con la scheda.
class _MoveWrap extends StatelessWidget {
  const _MoveWrap({
    required this.moves,
    required this.shown,
    required this.onTap,
    this.label,
    this.onErrorCard = false,
    super.key,
  });

  final List<ReviewMove> moves;
  final int shown;
  final ValueChanged<ReviewMoveGroup> onTap;
  final String? label;
  final bool onErrorCard;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final base = textTheme.bodyMedium;
    final flaggedBackground = onErrorCard
        ? colors.error
        : colors.errorContainer;
    final flaggedText = onErrorCard ? colors.onError : colors.onErrorContainer;
    final label = this.label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.small / 2),
              child: Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          for (final group in groupHalfTurns(moves))
            InkWell(
              key: ValueKey('review-move-${group.firstIndex}'),
              onTap: () => onTap(group),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: group.isFlagged ? flaggedBackground : null,
                  border: group.contains(shown)
                      ? Border.all(color: colors.primary, width: 2)
                      : null,
                  borderRadius: BorderRadius.circular(AppSpacing.small / 2),
                ),
                child: Text(
                  group.notation,
                  style: group.isFlagged
                      ? base?.copyWith(
                          color: flaggedText,
                          fontWeight: FontWeight.bold,
                        )
                      : base,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
