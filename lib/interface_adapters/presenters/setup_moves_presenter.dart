import 'dart:async';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';

/// Il presenter della sezione delle setup moves e degli algoritmi.
///
/// Sta tra le schermate (l'elenco e la modifica di una voce) e il
/// [SetupMovesEditor]: traduce le mosse in uso in un [SetupMovesViewState] e
/// inoltra la scrittura di una voce. Le regole (quali voci possono essere
/// vuote, il salvataggio) sono dell'editor.
///
/// Dà un nuovo stato su [changes] solo quando le mosse in uso cambiano, cioè
/// dopo una scrittura riuscita (anche se il salvataggio sul telefono no, perché
/// le mosse sono comunque in uso).
final class SetupMovesPresenter {
  /// Crea il presenter sopra [_editor].
  SetupMovesPresenter(this._editor);

  final SetupMovesEditor _editor;
  final StreamController<SetupMovesViewState> _changes =
      StreamController<SetupMovesViewState>.broadcast();

  /// Ciò che l'elenco mostra adesso.
  SetupMovesViewState get state {
    final data = _editor.data;
    return SetupMovesViewState([
      for (final entry in data.entries)
        SetupMovesRow(
          entry: entry,
          notation: data.algorithmOf(entry)!.toString(),
          customized: _editor.isCustomized(entry),
        ),
    ]);
  }

  /// Ogni nuovo stato, dopo una scrittura che ha cambiato le mosse in uso.
  /// Flusso broadcast.
  Stream<SetupMovesViewState> get changes => _changes.stream;

  /// Le mosse in uso della [entry], o null se la voce non c'è.
  String? notationOf(SetupMovesEntry entry) =>
      _editor.data.algorithmOf(entry)?.toString();

  /// Le mosse di default della [entry], o una stringa vuota se non ce ne
  /// sono.
  String defaultNotationOf(SetupMovesEntry entry) =>
      _editor.defaultOf(entry)?.toString() ?? '';

  /// Vero se la [entry] può avere zero mosse.
  bool allowsEmpty(SetupMovesEntry entry) =>
      SetupMovesEditor.allowsEmpty(entry);

  /// L'utente salva [notation] come mosse della [entry]. Dà l'esito
  /// dell'editor; se le mosse in uso sono cambiate manda il nuovo stato.
  Future<SetupMovesSaveResult> save(
    SetupMovesEntry entry,
    String notation,
  ) async {
    final result = await _editor.write(entry, notation);
    final changed =
        result == SetupMovesSaveResult.saved ||
        result == SetupMovesSaveResult.notPersisted;
    if (changed && !_changes.isClosed) {
      _changes.add(state);
    }
    return result;
  }

  /// Chiude [changes]. Non tocca l'editor, che ha un altro proprietario.
  Future<void> dispose() => _changes.close();
}
