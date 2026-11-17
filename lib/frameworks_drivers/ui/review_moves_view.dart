import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Le mosse dell'esecuzione divise per blocco: per ogni blocco il suo nome (per
/// esempio "Spigoli: B"), quando comincia e quanto dura, e le sue mosse una
/// dopo l'altra. Le mosse nei punti d'errore sono in evidenza, e un blocco che
/// ne contiene una porta un'icona di avviso.
///
/// Toccare un blocco porta la riproduzione al suo inizio, toccare una mossa
/// subito dopo quella mossa. Il blocco e la mossa dove la riproduzione si trova
/// sono segnati. Senza analisi (e quindi senza blocchi) le mosse stanno tutte
/// in un gruppo solo.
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
        Text(
          AppStrings.reviewMovesTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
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
                onTap: (move) => player.goTo(move.index + 1),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final block in review.blocks)
                  _BlockCard(
                    block: block,
                    moves: review.moves.sublist(block.firstMove, block.endMove),
                    shown: shown,
                    onTapBlock: () => player.goTo(block.firstMove),
                    onTapMove: (move) => player.goTo(move.index + 1),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Il nome di un blocco, con la scorciatoia e la variante della parità.
String _blockTitle(ReviewBlock block) {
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

/// Un blocco: nome, tempi e mosse.
class _BlockCard extends StatelessWidget {
  const _BlockCard({
    required this.block,
    required this.moves,
    required this.shown,
    required this.onTapBlock,
    required this.onTapMove,
  });

  final ReviewBlock block;
  final List<ReviewMove> moves;
  final int shown;
  final VoidCallback onTapBlock;
  final ValueChanged<ReviewMove> onTapMove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isCurrent = shown >= block.firstMove && shown < block.endMove;
    return Card(
      key: ValueKey('review-block-${block.index}'),
      color: isCurrent ? colors.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.small),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: ValueKey('review-block-title-${block.index}'),
              onTap: onTapBlock,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.small),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _blockTitle(block),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            AppStrings.reviewBlockTiming(
                              formatAttemptTime(block.start, decimals: 1),
                              formatAttemptTime(block.duration, decimals: 1),
                            ),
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
            ),
            _MoveWrap(moves: moves, shown: shown, onTap: onTapMove),
          ],
        ),
      ),
    );
  }
}

/// Le mosse in fila, che vanno a capo: quelle nei punti d'errore in evidenza,
/// l'ultima mostrata dalla riproduzione con un bordo.
class _MoveWrap extends StatelessWidget {
  const _MoveWrap({
    required this.moves,
    required this.shown,
    required this.onTap,
  });

  final List<ReviewMove> moves;
  final int shown;
  final ValueChanged<ReviewMove> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final base = Theme.of(context).textTheme.bodyLarge;
    return Wrap(
      spacing: AppSpacing.small / 2,
      runSpacing: AppSpacing.small / 2,
      children: [
        for (final move in moves)
          InkWell(
            key: ValueKey('review-move-${move.index}'),
            onTap: () => onTap(move),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.small,
                vertical: AppSpacing.small / 2,
              ),
              decoration: BoxDecoration(
                color: move.isFlagged ? colors.errorContainer : null,
                border: move.index == shown
                    ? Border.all(color: colors.primary, width: 2)
                    : null,
                borderRadius: BorderRadius.circular(AppSpacing.small / 2),
              ),
              child: Text(
                move.notation,
                style: move.isFlagged
                    ? base?.copyWith(
                        color: colors.onErrorContainer,
                        fontWeight: FontWeight.bold,
                      )
                    : base,
              ),
            ),
          ),
      ],
    );
  }
}
