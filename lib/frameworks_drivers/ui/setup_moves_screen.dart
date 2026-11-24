import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_edit_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_section_selector.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';

/// La chiave della riga di una voce nell'elenco, per ritrovarla nei test.
ValueKey<String> setupMovesRowKey(SetupMovesEntry entry) => ValueKey(
  'setup-row-${entry.kind.name}-${entry.letter ?? ''}-${entry.variant}',
);

/// La chiave del pulsante che apre la scelta dell'esercizio, per ritrovarlo
/// nei test.
const setupExerciseOpenKey = ValueKey('setup-exercise-open');

/// La sezione delle setup moves e degli algoritmi: l'elenco delle mosse che
/// l'utente usa, in tre sezioni a scelta, da ogni riga la modifica della voce
/// e, in alto, il pulsante dell'esercizio.
///
/// Sotto la spiegazione ci sono i pulsanti delle sezioni
/// ([SetupMovesSectionSelector]), fatti come quelli della revisione di una
/// solve: si sceglie una sezione e sotto si vedono solo le sue voci. Le
/// sezioni sono le stesse della scelta dell'esercizio: Spigoli (i setup delle
/// lettere e, in fondo, le scorciatoie), Angoli (i setup delle lettere e, in
/// fondo, le scorciatoie degli angoli, che per ora non ci sono) e Soli
/// algoritmi (lo scambio degli spigoli, quello degli angoli e la parità). Si
/// comincia dagli spigoli, e la scelta resta finché la schermata è aperta,
/// anche dopo aver modificato una voce.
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

/// L'elenco: la spiegazione, il pulsante dell'esercizio, i pulsanti delle
/// sezioni e le righe della sezione scelta.
class _SetupMovesList extends StatefulWidget {
  const _SetupMovesList({required this.state});

  final SetupMovesViewState state;

  @override
  State<_SetupMovesList> createState() => _SetupMovesListState();
}

class _SetupMovesListState extends State<_SetupMovesList> {
  /// La sezione che si vede. Si comincia dagli spigoli.
  ExerciseCategory _selected = ExerciseCategory.edges;

  @override
  Widget build(BuildContext context) {
    final sections = widget.state.sections;
    final children = <Widget>[
      const Text(AppStrings.setupMovesIntro),
      const SizedBox(height: AppSpacing.small),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonal(
          key: setupExerciseOpenKey,
          onPressed: _openExercise,
          child: const Text(AppStrings.setupExerciseOpen),
        ),
      ),
    ];
    if (sections.isNotEmpty) {
      // Se la sezione scelta non ha righe, si vede la prima che ne ha.
      final shown = sections.firstWhere(
        (section) => section.category == _selected,
        orElse: () => sections.first,
      );
      children
        ..add(const SizedBox(height: AppSpacing.medium))
        ..add(
          SetupMovesSectionSelector(
            sections: [for (final section in sections) section.category],
            selected: shown.category,
            onSelected: (category) => setState(() => _selected = category),
          ),
        )
        ..add(const SizedBox(height: AppSpacing.small))
        ..addAll([for (final row in shown.rows) _SetupMovesTile(row: row)]);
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
  void _openExercise() {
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
