import 'package:blindsolveit/entities/setup_moves_entry.dart';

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

/// Tutto ciò che la sezione delle setup moves e degli algoritmi mostra: le
/// righe dell'elenco, nell'ordine dei dati (i setup degli spigoli, quelli
/// degli angoli, le scorciatoie, gli algoritmi di scambio e la parità).
final class SetupMovesViewState {
  const SetupMovesViewState(this.rows);

  /// Le righe dell'elenco.
  final List<SetupMovesRow> rows;
}
