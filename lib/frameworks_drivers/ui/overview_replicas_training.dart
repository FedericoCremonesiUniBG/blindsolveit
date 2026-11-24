import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica_parts.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_section_selector.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

// Le repliche delle zone della trascrizione, delle setup moves e degli
// algoritmi, delle associazioni e dei dati (card #77): gli stessi componenti
// delle schermate vere, con i dati di `OverviewExample`.

/// La replica della [zone] della trascrizione delle mosse.
Widget transcriptionZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.transcriptionOrientation => const _TranscriptionOrientation(),
  OverviewZone.transcriptionStart => FilledButton(
    onPressed: noAction,
    child: const Text(AppStrings.transcriptionStart),
  ),
  OverviewZone.transcriptionMoves => const _TranscriptionMoves(),
  OverviewZone.transcriptionRewrite => const _TranscriptionRewrite(),
  _ => wrongZone(zone),
};

/// La replica della [zone] delle setup moves e degli algoritmi.
Widget algorithmsZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.algorithmsList => const _AlgorithmsList(),
  OverviewZone.algorithmsEdit => const _AlgorithmsEdit(),
  OverviewZone.algorithmsExercise => const _AlgorithmsExercise(),
  _ => wrongZone(zone),
};

/// La replica della [zone] delle associazioni tra lettere e parole.
Widget associationsZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.associationsLetters => const _AssociationsLetters(),
  OverviewZone.associationsWord => const _AssociationsWord(),
  OverviewZone.associationsTable => const _AssociationsTable(),
  OverviewZone.associationsExercise => const _AssociationsExercise(),
  _ => wrongZone(zone),
};

/// La replica della [zone] della schermata dei dati.
Widget dataZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.dataCategories => const _DataCategories(),
  OverviewZone.dataExport => const _DataExport(),
  OverviewZone.dataImport => const _DataImport(),
  _ => wrongZone(zone),
};

/// L'invito all'inizio e la scelta dell'orientamento: le vere rotelle, con lo
/// standard scelto. Le repliche non si toccano, quindi non si muovono.
class _TranscriptionOrientation extends StatelessWidget {
  const _TranscriptionOrientation();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.transcriptionIdleHint),
        const SizedBox(height: AppSpacing.medium),
        OrientationWheels(
          label: AppStrings.transcriptionOrientationLabel,
          selected: Orientation.standard,
          onChanged: (_) {},
        ),
      ],
    );
  }
}

/// La trascrizione finita: il numero di mosse, il testo e il pulsante per
/// copiarlo.
class _TranscriptionMoves extends StatelessWidget {
  const _TranscriptionMoves();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.transcriptionFinished,
          style: textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          AppStrings.transcriptionMoveCount(OverviewExample.transcriptionMoves),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.small),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    OverviewExample.transcription,
                    style: textTheme.titleLarge,
                  ),
                ),
                CopyButton(
                  tooltip: AppStrings.transcriptionCopy,
                  textOf: () => OverviewExample.transcription,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// La riscrittura: la spiegazione, la tastiera della notazione e i pulsanti.
class _TranscriptionRewrite extends StatelessWidget {
  const _TranscriptionRewrite();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.transcriptionRewriteHint),
        const SizedBox(height: AppSpacing.small),
        const ExampleNotation(
          text: OverviewExample.transcription,
          label: AppStrings.transcriptionKeyboardLabel,
        ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          onPressed: noAction,
          child: const Text(AppStrings.transcriptionRewrite),
        ),
        const SizedBox(height: AppSpacing.small),
        const Text(
          AppStrings.transcriptionRewriteAccepted,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.medium),
        OutlinedButton(
          onPressed: noAction,
          child: const Text(AppStrings.transcriptionNew),
        ),
      ],
    );
  }
}

/// L'elenco delle voci: la spiegazione, i pulsanti delle tre sezioni (il vero
/// [SetupMovesSectionSelector], con gli spigoli scelti) e le voci della
/// sezione scelta con le loro mosse. Le sezioni le decide lo stesso stato
/// della vista dell'elenco vero.
class _AlgorithmsList extends StatelessWidget {
  const _AlgorithmsList();

  @override
  Widget build(BuildContext context) {
    final state = SetupMovesViewState([
      for (final (entry, notation) in OverviewExample.setupRows)
        SetupMovesRow(entry: entry, notation: notation, customized: false),
    ]);
    final sections = state.sections;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.setupMovesIntro),
        const SizedBox(height: AppSpacing.medium),
        SetupMovesSectionSelector(
          sections: [for (final section in sections) section.category],
          selected: sections.first.category,
          onSelected: (_) {},
        ),
        const SizedBox(height: AppSpacing.small),
        for (final row in sections.first.rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(AppStrings.setupMovesEntryLabel(row.entry)),
            subtitle: Text(row.notation),
            trailing: const Icon(Icons.edit_outlined),
          ),
      ],
    );
  }
}

/// La modifica di una voce: la spiegazione, la tastiera, il predefinito, i
/// pulsanti e il salvataggio.
class _AlgorithmsEdit extends StatelessWidget {
  const _AlgorithmsEdit();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.setupMovesEditHint),
        const SizedBox(height: AppSpacing.medium),
        const ExampleNotation(text: OverviewExample.editedMoves),
        const SizedBox(height: AppSpacing.small),
        Text(AppStrings.setupMovesDefaultLine(OverviewExample.editedMoves)),
        const Text(AppStrings.setupMovesEmptyNotAllowed),
        const SizedBox(height: AppSpacing.medium),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            OutlinedButton(
              onPressed: noAction,
              child: const Text(AppStrings.setupMovesUseDefault),
            ),
            OutlinedButton(
              onPressed: noAction,
              child: const Text(AppStrings.setupMovesWriteWithCube),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          onPressed: noAction,
          child: const Text(AppStrings.setupMovesSave),
        ),
      ],
    );
  }
}

/// L'esercizio: il pulsante per cominciare e le tre scelte che propone.
class _AlgorithmsExercise extends StatelessWidget {
  const _AlgorithmsExercise();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: noAction,
            child: const Text(AppStrings.setupExerciseOpen),
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        const Text(AppStrings.setupExerciseChoicePrompt),
        const SizedBox(height: AppSpacing.medium),
        for (final category in ExerciseCategory.values)
          Card(
            child: ListTile(
              title: Text(AppStrings.setupExerciseCategory(category)),
              subtitle: Text(AppStrings.setupExerciseCategoryHint(category)),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
      ],
    );
  }
}

/// La scelta della coppia: il conto delle compilate, la prima e la seconda
/// lettera e il pulsante per deselezionarle.
class _AssociationsLetters extends StatelessWidget {
  const _AssociationsLetters();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.associationsCount(
            OverviewExample.associations.filledCount,
            LetterPair.count,
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        _LetterPicker(
          title: AppStrings.associationsFirst,
          letter: OverviewExample.pairFirst,
        ),
        const SizedBox(height: AppSpacing.medium),
        _LetterPicker(
          title: AppStrings.associationsSecond,
          letter: OverviewExample.pairSecond,
        ),
        const SizedBox(height: AppSpacing.small),
        const Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: noAction,
            child: Text(AppStrings.associationsDeselect),
          ),
        ),
      ],
    );
  }
}

/// La scelta di una lettera: le facce, con quella della [letter] scelta e
/// spente (con la lettera scelta si cambia faccia solo togliendola), e le
/// lettere della faccia.
class _LetterPicker extends StatelessWidget {
  const _LetterPicker({required this.title, required this.letter});

  final String title;
  final String letter;

  @override
  Widget build(BuildContext context) {
    final face = LetterFace.of(letter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            for (final option in LetterFace.values)
              ChoiceChip(
                label: Text(AppStrings.associationsFaceLabel(option)),
                showCheckmark: false,
                selected: option == face,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            for (final option in face.letters)
              ChoiceChip(
                label: Text(option),
                showCheckmark: false,
                selected: option == letter,
                onSelected: (_) {},
              ),
          ],
        ),
      ],
    );
  }
}

/// La parola della coppia scelta: la coppia, il campo con la parola e il
/// pulsante per salvarla.
class _AssociationsWord extends StatelessWidget {
  const _AssociationsWord();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pair = LetterPair(
      OverviewExample.pairFirst,
      OverviewExample.pairSecond,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.associationsPair(pair),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: AppStrings.associationsWordLabel,
            helperText: AppStrings.associationsWordHint,
          ),
          child: Text(
            OverviewExample.pairWord,
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          onPressed: noAction,
          child: const Text(AppStrings.associationsSave),
        ),
      ],
    );
  }
}

/// La tabella: il pulsante che la apre e, sotto, un angolo della tabella
/// con le coppie senza parola in rosso.
class _AssociationsTable extends StatelessWidget {
  const _AssociationsTable();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const letters = OverviewExample.tableLetters;
    Widget header(String letter) => Container(
      height: 40,
      alignment: Alignment.center,
      color: colors.surfaceContainerHighest,
      child: Text(
        letter,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    Widget cell(String? word) => Container(
      height: 48,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      color: word == null ? colors.errorContainer : colors.primaryContainer,
      child: word == null
          ? null
          : Text(
              word,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: noAction,
            child: const Text(AppStrings.associationsTable),
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        const Text(AppStrings.associationsTableHint),
        const SizedBox(height: AppSpacing.small),
        Table(
          border: TableBorder.all(color: colors.outline, width: 0.5),
          columnWidths: const {0: FixedColumnWidth(40)},
          children: [
            TableRow(
              children: [
                Container(height: 40, color: colors.surfaceContainerHighest),
                for (final letter in letters) header(letter),
              ],
            ),
            for (var row = 0; row < letters.length; row++)
              TableRow(
                children: [
                  header(letters[row]),
                  for (final word in OverviewExample.tableWords[row])
                    cell(word),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// La sezione dell'esercizio: il titolo, la spiegazione e il pulsante.
class _AssociationsExercise extends StatelessWidget {
  const _AssociationsExercise();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.associationsExerciseSection,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        const Text(AppStrings.associationsExerciseSectionHint),
        const SizedBox(height: AppSpacing.medium),
        FilledButton.tonal(
          onPressed: noAction,
          child: const Text(AppStrings.associationsExerciseOpen),
        ),
      ],
    );
  }
}

/// Le schede delle categorie di dati, ognuna con i suoi due pulsanti.
class _DataCategories extends StatelessWidget {
  const _DataCategories();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.dataIntro),
        const SizedBox(height: AppSpacing.medium),
        for (final category in DataCategory.values)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.dataCategoryName(category),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.small),
                  Text(AppStrings.dataCategoryHint(category)),
                  const SizedBox(height: AppSpacing.medium),
                  Wrap(
                    spacing: AppSpacing.small,
                    runSpacing: AppSpacing.small,
                    children: [
                      OutlinedButton(
                        onPressed: noAction,
                        child: const Text(AppStrings.dataExport),
                      ),
                      FilledButton.tonal(
                        onPressed: noAction,
                        child: const Text(AppStrings.dataImport),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Il pulsante per esportare e, sotto, l'avviso di file salvato.
class _DataExport extends StatelessWidget {
  const _DataExport();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: noAction,
            child: const Text(AppStrings.dataExport),
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Card(
          color: colors.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Text(
              AppStrings.dataExported,
              style: TextStyle(color: colors.onSecondaryContainer),
            ),
          ),
        ),
      ],
    );
  }
}

/// Il pulsante per importare e, sotto, la conferma che si chiede prima di
/// sostituire le associazioni attuali con quelle del file.
class _DataImport extends StatelessWidget {
  const _DataImport();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final package = AssociationsPackage(OverviewExample.associations);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(
            onPressed: noAction,
            child: const Text(AppStrings.dataImport),
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.dataConfirmTitle(package.category),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.small),
                Text(AppStrings.dataConfirmBody(package)),
                const SizedBox(height: AppSpacing.medium),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: AppSpacing.small,
                    children: [
                      TextButton(
                        onPressed: noAction,
                        child: const Text(AppStrings.dataConfirmCancel),
                      ),
                      FilledButton(
                        onPressed: noAction,
                        child: const Text(AppStrings.dataConfirmReplace),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
