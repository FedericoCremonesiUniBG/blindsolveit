import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';

/// Una chiamata a `saveNote`.
typedef _Call = ({int id, String note, Set<ErrorCause> causes});

void main() {
  late List<_Call> calls;
  late bool result;
  Object? failure;
  Completer<void>? gate;

  setUp(() {
    calls = [];
    result = true;
    failure = null;
    gate = null;
  });

  /// Il `saveNote` finto: registra le chiamate e risponde come dicono
  /// [result], [failure] e [gate].
  Future<bool> saveNote(
    int id, {
    required String note,
    required Set<ErrorCause> causes,
  }) async {
    calls.add((id: id, note: note, causes: causes));
    await gate?.future;
    final error = failure;
    if (error != null) {
      throw error;
    }
    return result;
  }

  ReviewNoteState create({
    String note = '',
    Set<ErrorCause> causes = const {},
    bool canHaveCause = true,
    bool disposeAtEnd = true,
  }) {
    final state = ReviewNoteState(
      attemptId: 7,
      note: note,
      causes: causes,
      canHaveCause: canHaveCause,
      saveNote: saveNote,
    );
    if (disposeAtEnd) {
      addTearDown(state.dispose);
    }
    return state;
  }

  /// Quante volte [state] ha avvisato che è cambiato.
  ({int Function() count}) countNotifications(ReviewNoteState state) {
    var count = 0;
    state.addListener(() => count++);
    return (count: () => count);
  }

  /// Scrive [text] come l'utente: nel campo e poi avvisando lo stato.
  void write(ReviewNoteState state, String text) {
    state.text.text = text;
    state.textChanged();
  }

  group('ReviewNoteState: partenza', () {
    test('senza nota il testo è vuoto e non ci sono cause', () {
      final state = create();

      expect(state.text.text, isEmpty);
      expect(state.causes, isEmpty);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
      expect(state.saving, isFalse);
      expect(state.status, NoteSaveStatus.none);
    });

    test('parte dalla nota e dalle cause salvate', () {
      final state = create(
        note: 'Mi sono confuso',
        causes: {ErrorCause.recall, ErrorCause.memo},
      );

      expect(state.text.text, 'Mi sono confuso');
      expect(state.causes, {ErrorCause.recall, ErrorCause.memo});
      expect(state.isChosen(ErrorCause.recall), isTrue);
      expect(state.isChosen(ErrorCause.memo), isTrue);
      expect(state.isChosen(ErrorCause.wrongSetup), isFalse);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
    });

    test('le cause date non si cambiano da fuori', () {
      final given = {ErrorCause.recall};
      final state = create(causes: given);

      given.add(ErrorCause.memo);
      state.causes.add(ErrorCause.wrongSetup);

      expect(state.causes, {ErrorCause.recall});
      expect(state.changed, isFalse);
    });

    test("conosce l'id della solve", () {
      expect(create().attemptId, 7);
    });
  });

  group('ReviewNoteState: modifica', () {
    test('cambiare il testo accende il salvataggio e avvisa', () {
      final state = create();
      final notifications = countNotifications(state);

      write(state, 'Un testo');

      expect(state.changed, isTrue);
      expect(state.canSave, isTrue);
      expect(notifications.count(), greaterThanOrEqualTo(1));
    });

    test('scegliere una causa lo accende e avvisa', () {
      final state = create();
      final notifications = countNotifications(state);

      state.setCause(ErrorCause.wrongSetup, chosen: true);

      expect(state.causes, {ErrorCause.wrongSetup});
      expect(state.isChosen(ErrorCause.wrongSetup), isTrue);
      expect(state.changed, isTrue);
      expect(notifications.count(), 1);
    });

    test('si possono scegliere più cause, una dopo l\'altra', () {
      final state = create();

      state.setCause(ErrorCause.recall, chosen: true);
      state.setCause(ErrorCause.memo, chosen: true);
      state.setCause(ErrorCause.parityError, chosen: true);

      expect(state.causes, {
        ErrorCause.recall,
        ErrorCause.memo,
        ErrorCause.parityError,
      });
    });

    test('togliere una causa scelta lo accende e lascia le altre', () {
      final state = create(causes: {ErrorCause.recall, ErrorCause.memo});

      state.setCause(ErrorCause.recall, chosen: false);

      expect(state.causes, {ErrorCause.memo});
      expect(state.changed, isTrue);
    });

    test('togliere tutte le cause lo accende', () {
      final state = create(causes: {ErrorCause.recall});

      state.setCause(ErrorCause.recall, chosen: false);

      expect(state.causes, isEmpty);
      expect(state.changed, isTrue);
    });

    test('scegliere una causa già scelta, o togliere una no, è inutile', () {
      final state = create(causes: {ErrorCause.memo});
      final notifications = countNotifications(state);

      state.setCause(ErrorCause.memo, chosen: true);
      state.setCause(ErrorCause.recall, chosen: false);

      expect(state.causes, {ErrorCause.memo});
      expect(state.changed, isFalse);
      expect(notifications.count(), 0);
    });

    test('tornare al testo e alle cause di partenza lo spegne', () {
      final state = create(
        note: 'Uguale',
        causes: {ErrorCause.memo, ErrorCause.recall},
      );
      write(state, 'Diverso');
      state.setCause(ErrorCause.recall, chosen: false);
      state.setCause(ErrorCause.wrongSetup, chosen: true);

      write(state, 'Uguale');
      expect(state.changed, isTrue);
      state.setCause(ErrorCause.wrongSetup, chosen: false);
      expect(state.changed, isTrue);
      state.setCause(ErrorCause.recall, chosen: true);

      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
    });

    test('lo stesso numero di cause ma diverse conta come cambiato', () {
      final state = create(causes: {ErrorCause.memo, ErrorCause.recall});

      state.setCause(ErrorCause.recall, chosen: false);
      state.setCause(ErrorCause.wrongSetup, chosen: true);

      expect(state.causes, hasLength(2));
      expect(state.changed, isTrue);
    });
  });

  group('ReviewNoteState: salvataggio', () {
    test('scrive la solve, il testo e le cause', () async {
      final state = create();
      write(state, 'Parità dimenticata');
      state.setCause(ErrorCause.parityError, chosen: true);
      state.setCause(ErrorCause.forgottenPieces, chosen: true);

      await state.save();

      // Un insieme non è uguale a un altro per identità: si confrontano i
      // campi uno per uno, non il record intero.
      expect(calls, hasLength(1));
      expect(calls.single.id, 7);
      expect(calls.single.note, 'Parità dimenticata');
      expect(calls.single.causes, {
        ErrorCause.parityError,
        ErrorCause.forgottenPieces,
      });
    });

    test("il testo si scrive com'è, senza tagliare gli spazi", () async {
      final state = create();
      write(state, '  con spazi  ');

      await state.save();

      expect(calls.single.note, '  con spazi  ');
    });

    test('dopo il salvataggio lo dice e non resta niente da salvare', () async {
      final state = create();
      write(state, 'Scritta');

      await state.save();

      expect(state.status, NoteSaveStatus.saved);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
      expect(state.saving, isFalse);
    });

    test("avvisa all'inizio e alla fine", () async {
      final state = create();
      write(state, 'Scritta');
      final notifications = countNotifications(state);

      await state.save();

      expect(notifications.count(), 2);
    });

    test('senza modifiche non scrive niente', () async {
      final state = create(note: 'Già scritta');

      await state.save();

      expect(calls, isEmpty);
      expect(state.status, NoteSaveStatus.none);
    });

    test('salvare due volte di fila scrive una volta sola', () async {
      final state = create();
      write(state, 'Una volta');

      await state.save();
      await state.save();

      expect(calls, hasLength(1));
    });

    test('una nuova modifica toglie la riga del salvataggio', () async {
      final state = create();
      write(state, 'Prima');
      await state.save();

      write(state, 'Prima e dopo');

      expect(state.status, NoteSaveStatus.none);
      expect(state.canSave, isTrue);
    });

    test('scegliere una causa toglie la riga del salvataggio', () async {
      final state = create();
      write(state, 'Prima');
      await state.save();

      state.setCause(ErrorCause.memo, chosen: true);

      expect(state.status, NoteSaveStatus.none);
    });

    test(
      'dopo il salvataggio le cause scritte sono quelle da cui si parte',
      () async {
        final state = create();
        state.setCause(ErrorCause.memo, chosen: true);
        state.setCause(ErrorCause.recall, chosen: true);
        await state.save();

        expect(state.changed, isFalse);
        state.setCause(ErrorCause.recall, chosen: false);
        expect(state.changed, isTrue);
        state.setCause(ErrorCause.recall, chosen: true);
        expect(state.changed, isFalse);
      },
    );

    test('un testo vuoto senza cause toglie la nota', () async {
      final state = create(
        note: 'Da togliere',
        causes: {ErrorCause.memo, ErrorCause.recall},
      );
      write(state, '');
      state.setCause(ErrorCause.memo, chosen: false);
      state.setCause(ErrorCause.recall, chosen: false);

      await state.save();

      expect(calls.single.note, isEmpty);
      expect(calls.single.causes, isEmpty);
    });

    test('mentre scrive non si può salvare né salvare ancora', () async {
      gate = Completer<void>();
      final state = create();
      write(state, 'In corso');

      final first = state.save();
      expect(state.saving, isTrue);
      expect(state.canSave, isFalse);
      expect(state.status, NoteSaveStatus.none);
      await state.save();
      gate!.complete();
      await first;

      expect(calls, hasLength(1));
      expect(state.saving, isFalse);
      expect(state.status, NoteSaveStatus.saved);
    });

    test('quello che si scrive mentre salva resta da salvare', () async {
      gate = Completer<void>();
      final state = create();
      write(state, 'Prima parte');
      final saving = state.save();

      write(state, 'Prima parte e seconda');
      gate!.complete();
      await saving;

      expect(calls.single.note, 'Prima parte');
      expect(state.changed, isTrue);
      expect(state.canSave, isTrue);
    });

    test('le cause scelte mentre salva restano da salvare', () async {
      gate = Completer<void>();
      final state = create();
      state.setCause(ErrorCause.memo, chosen: true);
      final saving = state.save();

      state.setCause(ErrorCause.recall, chosen: true);
      gate!.complete();
      await saving;

      expect(calls.single.causes, {ErrorCause.memo});
      expect(state.causes, {ErrorCause.memo, ErrorCause.recall});
      expect(state.changed, isTrue);
      expect(state.canSave, isTrue);
    });
  });

  group('ReviewNoteState: errori', () {
    test('se il deposito non scrive lo dice e tiene tutto', () async {
      result = false;
      final state = create();
      write(state, 'Non deve perdersi');
      state.setCause(ErrorCause.recall, chosen: true);
      state.setCause(ErrorCause.memo, chosen: true);

      await state.save();

      expect(state.status, NoteSaveStatus.failed);
      expect(state.text.text, 'Non deve perdersi');
      expect(state.causes, {ErrorCause.recall, ErrorCause.memo});
      expect(state.changed, isTrue);
      expect(state.canSave, isTrue);
      expect(state.saving, isFalse);
    });

    test('se il deposito dà errore lo dice, senza lanciarlo', () async {
      failure = StateError('database non scrivibile');
      final state = create();
      write(state, 'Non deve perdersi');

      await state.save();

      expect(state.status, NoteSaveStatus.failed);
      expect(state.canSave, isTrue);
    });

    test('dopo un errore si può riprovare e riesce', () async {
      failure = StateError('database non scrivibile');
      final state = create();
      write(state, 'Seconda volta');
      await state.save();
      failure = null;

      await state.save();

      expect(calls, hasLength(2));
      expect(state.status, NoteSaveStatus.saved);
      expect(state.changed, isFalse);
    });

    test('chiuso mentre scrive non avvisa più e non lancia', () async {
      gate = Completer<void>();
      final state = create(disposeAtEnd: false);
      write(state, 'Si chiude');
      final saving = state.save();

      state.dispose();
      gate!.complete();
      await saving;

      expect(calls.single.note, 'Si chiude');
    });
  });

  group('ReviewNoteState: solve senza cause', () {
    test('le cause già salvate si ignorano e non c\'è niente da salvare', () {
      final state = create(
        note: 'Riuscita',
        causes: {ErrorCause.recall, ErrorCause.memo},
        canHaveCause: false,
      );

      expect(state.canHaveCause, isFalse);
      expect(state.causes, isEmpty);
      expect(state.isChosen(ErrorCause.recall), isFalse);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
    });

    test('scegliere una causa non fa niente', () {
      final state = create(canHaveCause: false);
      final notifications = countNotifications(state);

      state.setCause(ErrorCause.memo, chosen: true);

      expect(state.causes, isEmpty);
      expect(state.changed, isFalse);
      expect(notifications.count(), 0);
    });

    test('salvando il testo le cause vecchie si tolgono', () async {
      final state = create(
        note: 'Riuscita',
        causes: {ErrorCause.recall},
        canHaveCause: false,
      );
      write(state, 'Riuscita bene');

      await state.save();

      expect(calls.single.note, 'Riuscita bene');
      expect(calls.single.causes, isEmpty);
    });

    test('con le cause possibili, le cause si salvano', () async {
      final state = create(causes: {ErrorCause.recall, ErrorCause.memo});
      write(state, 'Un testo');

      await state.save();

      expect(calls.single.causes, {ErrorCause.recall, ErrorCause.memo});
    });
  });
}
