import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

/// La chiave del pulsante di una sezione dell'elenco, per ritrovarlo nei test.
ValueKey<String> setupMovesSectionKey(ExerciseCategory category) =>
    ValueKey('setup-section-${category.name}');

/// I pulsanti per scegliere quale sezione dell'elenco delle setup moves e degli
/// algoritmi vedere, fatti come quelli della revisione di una solve: uno per
/// ogni sezione di [sections], quella [selected] è evidenziata. Vanno a capo se
/// lo schermo è stretto.
///
/// Le sezioni sono gli ambiti dell'esercizio, con i loro nomi: Spigoli, Angoli
/// e Soli algoritmi.
class SetupMovesSectionSelector extends StatelessWidget {
  const SetupMovesSectionSelector({
    required this.sections,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<ExerciseCategory> sections;
  final ExerciseCategory selected;

  /// Chiamata con la sezione scelta dall'utente.
  final ValueChanged<ExerciseCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.small,
      children: [
        for (final category in sections)
          ChoiceChip(
            key: setupMovesSectionKey(category),
            label: Text(AppStrings.setupMovesSection(category)),
            selected: category == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(category),
          ),
      ],
    );
  }
}
