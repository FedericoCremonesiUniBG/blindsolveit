import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_edit_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_choice_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';

/// La chiave della riga di una voce nell'elenco, per ritrovarla nei test.
ValueKey<String> setupMovesRowKey(SetupMovesEntry entry) => ValueKey(
  'setup-row-${entry.kind.name}-${entry.letter ?? ''}-${entry.variant}',
);

/// La chiave del pulsante che apre la scelta dell'esercizio, per ritrovarlo
/// nei test.
const setupExerciseOpenKey = ValueKey('setup-exercise-open');

/// La sezione delle setup moves e degli algoritmi: l'elenco delle mosse che
/// l'utente usa, a gruppi, da ogni riga la modifica della voce e, in alto, il
/// pulsante dell'esercizio.
///
/// Le righe dicono la voce, le sue mosse in notazione e se l'utente le ha
/// cambiate rispetto a quelle di default. Dopo un salvataggio una scritta
/// avvisa se le mosse sono salvate sul telefono o se valgono solo finché
/// l'app resta aperta.
///
/// **Una sola attività sulle mosse alla volta.** L'elenco e la modifica non
/// usano il cubo, a parte la trascrizione che la modifica apre per scrivere le
/// mosse dal cubo; l'esercizio lo usa, ed è l'unica attività sulle mosse
/// mentre è aperto. Come tutte le sezioni, si aprono sopra la schermata
/// iniziale, senza barra in basso né collegamenti ad altre sezioni o alla
/// schermata di connessione.
class SetupMovesScreen extends ConsumerWidget {
  const SetupMovesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presenter = ref.watch(setupMovesPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionAlgorithms)),
      body: ScreenBody(
        child: StreamBuilder<SetupMovesViewState>(
          stream: presenter.changes,
          initialData: presenter.state,
          builder: (context, snapshot) =>
              _SetupMovesList(state: snapshot.requireData),
        ),
      ),
    );
  }
}

/// L'elenco: la spiegazione e, per ogni gruppo di voci, il titolo e le righe.
class _SetupMovesList extends StatelessWidget {
  const _SetupMovesList({required this.state});

  final SetupMovesViewState state;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final children = <Widget>[
      const Text(AppStrings.setupMovesIntro),
      const SizedBox(height: AppSpacing.small),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonal(
          key: setupExerciseOpenKey,
          onPressed: () => _openExercise(context),
          child: const Text(AppStrings.setupExerciseOpen),
        ),
      ),
    ];
    String? lastGroup;
    for (final row in state.rows) {
      final group = AppStrings.setupMovesGroup(row.entry.kind);
      if (group != lastGroup) {
        lastGroup = group;
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.medium),
            child: Text(group, style: titleStyle),
          ),
        );
      }
      children.add(_SetupMovesTile(row: row));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  /// Apre la scelta dell'esercizio sopra l'elenco.
  void _openExercise(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const SetupMovesExerciseChoiceScreen()),
    );
  }
}

/// Una riga dell'elenco: il nome della voce, le sue mosse e, se sono state
/// cambiate, la scritta che lo dice. Il tocco apre la modifica.
class _SetupMovesTile extends StatelessWidget {
  const _SetupMovesTile({required this.row});

  final SetupMovesRow row;

  @override
  Widget build(BuildContext context) {
    final notation = row.notation;
    return ListTile(
      key: setupMovesRowKey(row.entry),
      contentPadding: EdgeInsets.zero,
      title: Text(AppStrings.setupMovesEntryLabel(row.entry)),
      subtitle: Text(
        notation.isEmpty ? AppStrings.setupMovesNoMoves : notation,
      ),
      trailing: row.customized
          ? const Text(AppStrings.setupMovesCustomized)
          : const Icon(Icons.edit_outlined),
      onTap: () => _edit(context),
    );
  }

  /// Apre la modifica della voce e, quando si chiude con un salvataggio,
  /// dice come è andato.
  Future<void> _edit(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await Navigator.of(context).push<SetupMovesSaveResult>(
      MaterialPageRoute(builder: (_) => SetupMovesEditScreen(entry: row.entry)),
    );
    if (result != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.setupMovesSaveResult(result))),
      );
    }
  }
}
