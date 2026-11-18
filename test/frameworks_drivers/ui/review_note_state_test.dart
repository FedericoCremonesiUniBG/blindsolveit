import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';

/// Una chiamata a `saveNote`.
typedef _Call = ({int id, String note, ErrorCause? cause});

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
    ErrorCause? cause,
  }) async {
    calls.add((id: id, note: note, cause: cause));
    await gate?.future;
    final error = failure;
    if (error != null) {
      throw error;
    }
    return result;
  }

  ReviewNoteState create({
    String note = '',
    ErrorCause? cause,
    bool canHaveCause = true,
    bool disposeAtEnd = true,
  }) {
    final state = ReviewNoteState(
      attemptId: 7,
      note: note,
      cause: cause,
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
    test("senza nota il testo è vuoto e non c'è causa", () {
      final state = create();

      expect(state.text.text, isEmpty);
      expect(state.cause, isNull);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
      expect(state.saving, isFalse);
      expect(state.status, NoteSaveStatus.none);
    });

    test('parte dalla nota e dalla causa salvate', () {
      final state = create(note: 'Mi sono confuso', cause: ErrorCause.recall);

      expect(state.text.text, 'Mi sono confuso');
      expect(state.cause, ErrorCause.recall);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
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

      state.chooseCause(ErrorCause.wrongSetup);

      expect(state.cause, ErrorCause.wrongSetup);
      expect(state.changed, isTrue);
      expect(notifications.count(), 1);
    });

    test('togliere la causa scelta lo accende', () {
      final state = create(cause: ErrorCause.recall);

      state.chooseCause(null);

      expect(state.cause, isNull);
      expect(state.changed, isTrue);
    });

    test('tornare al testo e alla causa di partenza lo spegne', () {
      final state = create(note: 'Uguale', cause: ErrorCause.memo);
      write(state, 'Diverso');
      state.chooseCause(ErrorCause.recall);

      write(state, 'Uguale');
      expect(state.changed, isTrue);
      state.chooseCause(ErrorCause.memo);

      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
    });
  });

  group('ReviewNoteState: salvataggio', () {
    test('scrive la solve, il testo e la causa', () async {
      final state = create();
      write(state, 'Parità dimenticata');
      state.chooseCause(ErrorCause.parityError);

      await state.save();

      expect(calls, [
        (id: 7, note: 'Parità dimenticata', cause: ErrorCause.parityError),
      ]);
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

      state.chooseCause(ErrorCause.memo);

      expect(state.status, NoteSaveStatus.none);
    });

    test('un testo vuoto senza causa toglie la nota', () async {
      final state = create(note: 'Da togliere', cause: ErrorCause.memo);
      write(state, '');
      state.chooseCause(null);

      await state.save();

      expect(calls.single.note, isEmpty);
      expect(calls.single.cause, isNull);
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
  });

  group('ReviewNoteState: errori', () {
    test('se il deposito non scrive lo dice e tiene tutto', () async {
      result = false;
      final state = create();
      write(state, 'Non deve perdersi');
      state.chooseCause(ErrorCause.recall);

      await state.save();

      expect(state.status, NoteSaveStatus.failed);
      expect(state.text.text, 'Non deve perdersi');
      expect(state.cause, ErrorCause.recall);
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

  group('ReviewNoteState: solve senza causa', () {
    test("la causa già salvata si ignora e non c'è niente da salvare", () {
      final state = create(
        note: 'Riuscita',
        cause: ErrorCause.recall,
        canHaveCause: false,
      );

      expect(state.canHaveCause, isFalse);
      expect(state.cause, isNull);
      expect(state.changed, isFalse);
      expect(state.canSave, isFalse);
    });

    test('scegliere una causa non fa niente', () {
      final state = create(canHaveCause: false);
      final notifications = countNotifications(state);

      state.chooseCause(ErrorCause.memo);

      expect(state.cause, isNull);
      expect(state.changed, isFalse);
      expect(notifications.count(), 0);
    });

    test('salvando il testo la causa vecchia si toglie', () async {
      final state = create(
        note: 'Riuscita',
        cause: ErrorCause.recall,
        canHaveCause: false,
      );
      write(state, 'Riuscita bene');

      await state.save();

      expect(calls.single.note, 'Riuscita bene');
      expect(calls.single.cause, isNull);
    });

    test('con la causa possibile, la causa si salva', () async {
      final state = create(cause: ErrorCause.recall);
      write(state, 'Un testo');

      await state.save();

      expect(calls.single.cause, ErrorCause.recall);
    });
  });
}
