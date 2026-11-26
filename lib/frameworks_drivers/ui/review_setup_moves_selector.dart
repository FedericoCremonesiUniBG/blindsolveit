import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// La scelta delle setup moves e degli algoritmi con cui la revisione analizza
/// la solve: quelli salvati nel tentativo, che l'utente aveva quando l'ha
/// fatta, o quelli attuali, per rivedere una solve fatta prima di cambiarli.
///
/// Due pulsanti affiancati, quello [selected] è evidenziato, e sotto una
/// riga che dice che cosa vale la scelta fatta. La scelta cambia solo la
/// vista: la solve salvata non cambia.
class ReviewSetupMovesSelector extends StatelessWidget {
  const ReviewSetupMovesSelector({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final ReviewSetupMoves selected;

  /// Chiamata con la scelta dell'utente.
  final ValueChanged<ReviewSetupMoves> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = selected == ReviewSetupMoves.current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.reviewSetupMovesTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.small),
        SegmentedButton<ReviewSetupMoves>(
          key: const ValueKey('review-setup-moves'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: ReviewSetupMoves.attempt,
              label: Text(AppStrings.reviewSetupMovesAttempt),
            ),
            ButtonSegment(
              value: ReviewSetupMoves.current,
              label: Text(AppStrings.reviewSetupMovesCurrent),
            ),
          ],
          selected: {selected},
          onSelectionChanged: (selection) => onSelected(selection.first),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          current
              ? AppStrings.reviewSetupMovesCurrentHint
              : AppStrings.reviewSetupMovesAttemptHint,
          key: const ValueKey('review-setup-moves-hint'),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
