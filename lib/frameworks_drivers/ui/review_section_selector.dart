import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

/// Le tre sezioni della revisione tra cui si sceglie quella da vedere: le mosse
/// divise per blocco, le lettere con la parità, l'esito con le cause e la
/// nota.
enum ReviewSection {
  moves,
  letters,
  outcome;

  /// Il nome della sezione, quello che c'è sul suo pulsante.
  String get label => switch (this) {
    moves => AppStrings.reviewMovesTitle,
    letters => AppStrings.reviewLettersTitle,
    outcome => AppStrings.reviewDiagnosisTitle,
  };
}

/// I pulsanti per scegliere quale sezione della revisione vedere: uno per
/// ogni sezione di [sections], quella [selected] è evidenziata. Vanno a capo
/// se lo schermo è stretto.
class ReviewSectionSelector extends StatelessWidget {
  const ReviewSectionSelector({
    required this.sections,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<ReviewSection> sections;
  final ReviewSection selected;

  /// Chiamata con la sezione scelta dall'utente.
  final ValueChanged<ReviewSection> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.small,
      children: [
        for (final section in sections)
          ChoiceChip(
            key: ValueKey('review-section-${section.name}'),
            label: Text(section.label),
            selected: section == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(section),
          ),
      ],
    );
  }
}
