import 'dart:async';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_view_state.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

/// Il presenter della sezione delle associazioni tra coppie di lettere e
/// parole.
///
/// Sta tra la schermata e il [WordAssociationManager]: tiene a che punto è la
/// scelta della coppia (faccia e lettera, due volte), la traduce in un
/// [WordAssociationsViewState] e inoltra la scrittura della parola. Le regole
/// (la forma delle parole, il salvataggio) sono del manager.
///
/// **La scelta.** Toccare un bottone già scelto (una faccia o una lettera) ne
/// annulla la scelta. Scelta una lettera, la faccia della stessa riga non si
/// può più cambiare finché la lettera non è annullata; [clearSelection]
/// annulla tutto in un colpo.
///
/// Dà un nuovo stato su [changes] a ogni passo della scelta che cambia
/// qualcosa e dopo ogni scrittura che cambia le associazioni (anche se il
/// salvataggio sul telefono non riesce, perché valgono lo stesso).
final class WordAssociationsPresenter {
  /// Crea il presenter sopra [_manager], che ha già letto le associazioni.
  WordAssociationsPresenter(this._manager);

  final WordAssociationManager _manager;
  final StreamController<WordAssociationsViewState> _changes =
      StreamController<WordAssociationsViewState>.broadcast();

  LetterFace? _firstFace;
  String? _firstLetter;
  LetterFace? _secondFace;
  String? _secondLetter;

  /// Le associazioni in uso, per mostrarle tutte (la tabella).
  WordAssociations get associations => _manager.current;

  /// Ciò che la sezione mostra adesso.
  WordAssociationsViewState get state {
    final first = _firstLetter;
    final second = _secondLetter;
    final pair = first != null && second != null
        ? LetterPair(first, second)
        : null;
    return WordAssociationsViewState(
      firstFace: _firstFace,
      firstLetter: first,
      secondFace: _secondFace,
      secondLetter: second,
      pair: pair,
      word: pair == null ? '' : _manager.current.wordOf(pair) ?? '',
      filledCount: _manager.current.filledCount,
    );
  }

  /// Ogni nuovo stato, dopo un passo della scelta o una scrittura che hanno
  /// cambiato qualcosa. Flusso broadcast.
  Stream<WordAssociationsViewState> get changes => _changes.stream;

  /// L'utente tocca la [face] della prima lettera: la sceglie oppure, se era
  /// già quella scelta, annulla la scelta. Non fa niente finché la prima
  /// lettera è scelta: per cambiare faccia bisogna prima annullare la lettera.
  void selectFirstFace(LetterFace face) {
    if (_firstLetter != null) {
      return;
    }
    _firstFace = face == _firstFace ? null : face;
    _emit();
  }

  /// L'utente tocca la prima [letter]: la sceglie oppure, se era già quella
  /// scelta, la annulla. Non fa niente se la faccia non è scelta o la lettera
  /// non è una delle sue quattro.
  void selectFirstLetter(String letter) {
    final face = _firstFace;
    if (face == null || !face.letters.contains(letter)) {
      return;
    }
    _firstLetter = letter == _firstLetter ? null : letter;
    _emit();
  }

  /// L'utente tocca la [face] della seconda lettera: la sceglie oppure, se
  /// era già quella scelta, annulla la scelta. Non fa niente finché la seconda
  /// lettera è scelta: per cambiare faccia bisogna prima annullare la lettera.
  void selectSecondFace(LetterFace face) {
    if (_secondLetter != null) {
      return;
    }
    _secondFace = face == _secondFace ? null : face;
    _emit();
  }

  /// L'utente tocca la seconda [letter]: la sceglie oppure, se era già quella
  /// scelta, la annulla. Non fa niente se la faccia non è scelta o la lettera
  /// non è una delle sue quattro.
  void selectSecondLetter(String letter) {
    final face = _secondFace;
    if (face == null || !face.letters.contains(letter)) {
      return;
    }
    _secondLetter = letter == _secondLetter ? null : letter;
    _emit();
  }

  /// Annulla tutta la scelta, facce e lettere di tutte e due le lettere, per
  /// ricominciare. Non fa niente se non c'è niente di scelto.
  void clearSelection() {
    if (!state.hasSelection) {
      return;
    }
    _firstFace = null;
    _firstLetter = null;
    _secondFace = null;
    _secondLetter = null;
    _emit();
  }

  /// Sceglie tutta la [pair] in una volta (per esempio dalla tabella): le due
  /// facce e le due lettere.
  void selectPair(LetterPair pair) {
    _firstFace = pair.firstFace;
    _firstLetter = pair.first;
    _secondFace = pair.secondFace;
    _secondLetter = pair.second;
    _emit();
  }

  /// L'utente salva [text] come parola della coppia scelta. Dà l'esito del
  /// manager, o null se non c'è una coppia scelta (non cambia niente). Se le
  /// associazioni sono cambiate manda il nuovo stato.
  Future<WordAssociationSaveResult?> save(String text) async {
    final pair = state.pair;
    if (pair == null) {
      return null;
    }
    final before = _manager.current;
    final result = await _manager.write(pair, text);
    if (_manager.current != before) {
      _emit();
    }
    return result;
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }

  /// Chiude [changes]. Non tocca il manager, che ha un altro proprietario.
  Future<void> dispose() => _changes.close();
}
