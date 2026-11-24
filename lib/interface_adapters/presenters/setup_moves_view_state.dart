import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

/// Una riga dell'elenco delle setup moves e degli algoritmi: la voce, le sue
/// mosse in notazione e se l'utente le ha cambiate.
final class SetupMovesRow {
  const SetupMovesRow({
    required this.entry,
    required this.notation,
    required this.customized,
  });

  /// La voce: il tipo, la lettera e la variante.
  final SetupMovesEntry entry;

  /// Le mosse in uso, con le mosse separate da uno spazio. Vuota per un
  /// setup senza mosse.
  final String notation;

  /// Vero se le mosse sono diverse da quelle di default.
  final bool customized;
}

/// Una sezione dell'elenco: l'ambito, che è anche il suo titolo, e le righe
/// che contiene.
final class SetupMovesSection {
  const SetupMovesSection(this.category, this.rows);

  /// L'ambito della sezione, lo stesso della scelta dell'esercizio.
  final ExerciseCategory category;

  /// Le righe della sezione, nell'ordine dei dati.
  final List<SetupMovesRow> rows;
}

/// Tutto ciò che la sezione delle setup moves e degli algoritmi mostra: le
/// righe dell'elenco, nell'ordine dei dati (i setup degli spigoli, quelli
/// degli angoli, le scorciatoie, gli algoritmi di scambio e la parità), e le
/// stesse righe divise nelle sezioni in cui si vedono.
final class SetupMovesViewState {
  const SetupMovesViewState(this.rows);

  /// Le righe dell'elenco.
  final List<SetupMovesRow> rows;

  /// La sezione in cui sta una voce di tipo [kind]: la stessa divisione
  /// dell'esercizio. Una scorciatoia sta con gli spigoli, perché l'esercizio
  /// la chiede insieme alla lettera; una scorciatoia degli angoli, se mai ce
  /// ne sarà una, starà con gli angoli. Gli algoritmi di scambio e quelli di
  /// parità stanno insieme, da soli.
  static ExerciseCategory sectionOf(SetupMovesKind kind) => switch (kind) {
    SetupMovesKind.edgeSetup ||
    SetupMovesKind.edgeShortcut => ExerciseCategory.edges,
    SetupMovesKind.cornerSetup => ExerciseCategory.corners,
    SetupMovesKind.edgeAlgorithm ||
    SetupMovesKind.cornerAlgorithm ||
    SetupMovesKind.parityAlgorithm => ExerciseCategory.algorithms,
  };

  /// Le righe divise nelle sezioni dell'elenco, nell'ordine degli ambiti
  /// dell'esercizio: gli spigoli, gli angoli e i soli algoritmi. In ogni
  /// sezione le righe restano nell'ordine dei dati, quindi in quella degli
  /// spigoli le scorciatoie vengono dopo i setup. Una sezione senza righe non
  /// c'è.
  List<SetupMovesSection> get sections => [
    for (final category in ExerciseCategory.values)
      if (rows.any((row) => sectionOf(row.entry.kind) == category))
        SetupMovesSection(category, [
          for (final row in rows)
            if (sectionOf(row.entry.kind) == category) row,
        ]),
  ];
}
