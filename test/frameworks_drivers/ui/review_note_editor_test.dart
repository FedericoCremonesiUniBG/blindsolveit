import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_editor.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';

import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

const _fieldKey = ValueKey('review-note-field');
const _causeKey = ValueKey('review-note-cause');
const _saveKey = ValueKey('review-note-save');
const _statusKey = ValueKey('review-note-status');

const _toggleKey = ValueKey('toggle-editor');

/// Chi tiene lo stato della nota, come fa la schermata di revisione: la scelta
/// della causa e il campo della nota sono due widget che lo condividono. Il
/// pulsante [_toggleKey] toglie e rimette il campo della nota, come quando si
/// cambia sezione.
class _Editor extends ConsumerStatefulWidget {
  const _Editor({this.note = '', this.cause, this.canHaveCause = true});

  final String note;
  final ErrorCause? cause;
  final bool canHaveCause;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final ReviewNoteState _state;
  bool _showNote = true;

  @override
  void initState() {
    super.initState();
    _state = ReviewNoteState(
      attemptId: 1,
      note: widget.note,
      cause: widget.cause,
      canHaveCause: widget.canHaveCause,
      saveNote: (id, {required note, cause}) =>
          ref.read(saveNoteProvider)(id, note: note, cause: cause),
    );
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ReviewCauseField(state: _state),
        TextButton(
          key: _toggleKey,
          onPressed: () => setState(() => _showNote = !_showNote),
          child: const Text('Cambia sezione'),
        ),
        if (_showNote) ReviewNoteEditor(state: _state),
      ],
    );
  }
}

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
    repository.saved.add(reviewSaved());
  });

  /// L'editor della nota della solve 1, con la nota e la causa date.
  Future<void> showEditor(
    WidgetTester tester, {
    String note = '',
    ErrorCause? cause,
    bool canHaveCause = true,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: _Editor(
                note: note,
                cause: cause,
                canHaveCause: canHaveCause,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Come [showEditor], ma l'editor sta in una schermata aperta sopra
  /// un'altra, che si può chiudere lasciando vivo il resto dell'app.
  Future<void> showEditorInRoute(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: SingleChildScrollView(child: _Editor()),
                    ),
                  ),
                ),
                child: const Text('Apri'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  /// Scrive [text] nel campo della nota, come farebbe l'utente.
  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(_fieldKey), text);
    await tester.pump();
  }

  /// Sceglie [cause] nell'elenco delle cause (`null` per nessuna).
  Future<void> choose(WidgetTester tester, ErrorCause? cause) async {
    final dropdown = tester.widget<DropdownButton<ErrorCause?>>(
      find.byKey(_causeKey),
    );
    dropdown.onChanged!(cause);
    await tester.pump();
  }

  /// Toglie e rimette il campo della nota, come cambiare sezione.
  Future<void> toggleNote(WidgetTester tester) async {
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();
  }

  ErrorCause? chosen(WidgetTester tester) =>
      tester.widget<DropdownButton<ErrorCause?>>(find.byKey(_causeKey)).value;

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(find.byKey(_fieldKey)).controller!.text;

  FilledButton saveButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(_saveKey));

  /// Salva e lascia arrivare la risposta del deposito.
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(_saveKey));
    await tester.pump();
    await tester.pump();
  }

  group('ReviewNoteEditor: partenza', () {
    testWidgets('senza nota il campo è vuoto e nessuna causa è scelta', (
      tester,
    ) async {
      await showEditor(tester);

      expect(fieldText(tester), isEmpty);
      expect(chosen(tester), isNull);
      expect(find.text(AppStrings.reviewNoteTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewNoteNoCause), findsOneWidget);
    });

    testWidgets('parte dalla nota e dalla causa già salvate', (tester) async {
      await showEditor(
        tester,
        note: 'Ho sbagliato la memo',
        cause: ErrorCause.memo,
      );

      expect(fieldText(tester), 'Ho sbagliato la memo');
      expect(chosen(tester), ErrorCause.memo);
    });

    testWidgets('le scelte sono nessuna causa e tutte e sette le cause', (
      tester,
    ) async {
      await showEditor(tester);

      final dropdown = tester.widget<DropdownButton<ErrorCause?>>(
        find.byKey(_causeKey),
      );

      expect(dropdown.items!.map((item) => item.value), [
        null,
        ...ErrorCause.values,
      ]);
      expect(ErrorCause.values, hasLength(7));
    });

    testWidgets('il pulsante è spento finché non cambia qualcosa', (
      tester,
    ) async {
      await showEditor(tester, note: 'Già scritta', cause: ErrorCause.recall);

      expect(saveButton(tester).onPressed, isNull);
      expect(find.byKey(_statusKey), findsNothing);
    });
  });

  group('ReviewNoteEditor: modifica', () {
    testWidgets('scrivere un testo accende il pulsante', (tester) async {
      await showEditor(tester);

      await write(tester, 'Un testo');

      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('scegliere una causa accende il pulsante', (tester) async {
      await showEditor(tester);

      await choose(tester, ErrorCause.wrongSetup);

      expect(chosen(tester), ErrorCause.wrongSetup);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('tornare al testo di partenza spegne il pulsante', (
      tester,
    ) async {
      await showEditor(tester, note: 'Uguale');
      await write(tester, 'Diverso');

      await write(tester, 'Uguale');

      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('togliere la causa scelta accende il pulsante', (tester) async {
      await showEditor(tester, cause: ErrorCause.recall);

      await choose(tester, null);

      expect(chosen(tester), isNull);
      expect(saveButton(tester).onPressed, isNotNull);
    });
  });

  group('ReviewNoteEditor: salvataggio', () {
    testWidgets('scrive nel deposito il testo e la causa', (tester) async {
      await showEditor(tester);
      await write(tester, 'Parità dimenticata');
      await choose(tester, ErrorCause.parityError);

      await save(tester);

      expect(repository.noteCalls, 1);
      final saved = repository.saved.single;
      expect(saved.note, 'Parità dimenticata');
      expect(saved.userCause, ErrorCause.parityError);
    });

    testWidgets("il testo si scrive com'è, senza tagliare gli spazi", (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, '  con spazi  ');

      await save(tester);

      expect(repository.saved.single.note, '  con spazi  ');
    });

    testWidgets('dopo il salvataggio lo dice e spegne il pulsante', (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, 'Scritta');

      await save(tester);

      final status = tester.widget<Text>(find.byKey(_statusKey));
      expect(status.data, AppStrings.reviewNoteSaved);
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('una nuova modifica fa sparire la riga e riaccende', (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, 'Prima');
      await save(tester);

      await write(tester, 'Prima e dopo');

      expect(find.byKey(_statusKey), findsNothing);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('un testo vuoto senza causa toglie la nota', (tester) async {
      repository.saved
        ..clear()
        ..add(reviewSaved(note: 'Da togliere', userCause: ErrorCause.memo));
      await showEditor(tester, note: 'Da togliere', cause: ErrorCause.memo);
      await write(tester, '');
      await choose(tester, null);

      await save(tester);

      final saved = repository.saved.single;
      expect(saved.note, isEmpty);
      expect(saved.userCause, isNull);
      expect(saved.summary.hasNote, isFalse);
    });

    testWidgets('mentre scrive il pulsante è spento', (tester) async {
      final gate = Completer<void>();
      repository.noteGate = gate;
      await showEditor(tester);
      await write(tester, 'In corso');

      await tester.tap(find.byKey(_saveKey));
      await tester.pump();

      expect(saveButton(tester).onPressed, isNull);
      expect(find.byKey(_statusKey), findsNothing);

      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(saveButton(tester).onPressed, isNull);
      expect(find.byKey(_statusKey), findsOneWidget);
    });
  });

  group('ReviewNoteEditor: solve riuscita senza causa', () {
    testWidgets('non offre la scelta della causa, ma la nota sì', (
      tester,
    ) async {
      await showEditor(tester, canHaveCause: false);

      expect(find.byKey(_causeKey), findsNothing);
      expect(find.text(AppStrings.reviewNoteCauseLabel), findsNothing);
      expect(find.byKey(_fieldKey), findsOneWidget);
      expect(find.byKey(_saveKey), findsOneWidget);
    });

    testWidgets('una causa già salvata non accende il pulsante', (
      tester,
    ) async {
      await showEditor(
        tester,
        note: 'Riuscita',
        cause: ErrorCause.recall,
        canHaveCause: false,
      );

      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('salvando la nota la causa vecchia si toglie', (tester) async {
      repository.saved
        ..clear()
        ..add(reviewSaved(note: 'Riuscita', userCause: ErrorCause.recall));
      await showEditor(
        tester,
        note: 'Riuscita',
        cause: ErrorCause.recall,
        canHaveCause: false,
      );
      await write(tester, 'Riuscita bene');

      await save(tester);

      final saved = repository.saved.single;
      expect(saved.note, 'Riuscita bene');
      expect(saved.userCause, isNull);
    });
  });

  group('ReviewNoteEditor: cambio di sezione', () {
    testWidgets('togliere e rimettere il campo tiene il testo scritto', (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, 'Non ancora salvata');

      await toggleNote(tester);
      expect(find.byKey(_fieldKey), findsNothing);
      await toggleNote(tester);

      expect(fieldText(tester), 'Non ancora salvata');
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('una causa scelta con il campo tolto si salva lo stesso', (
      tester,
    ) async {
      await showEditor(tester);
      await toggleNote(tester);
      await choose(tester, ErrorCause.recall);

      await toggleNote(tester);
      await save(tester);

      expect(repository.saved.single.userCause, ErrorCause.recall);
    });

    testWidgets('la riga del salvataggio resta dopo averlo rimesso', (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, 'Salvata');
      await save(tester);

      await toggleNote(tester);
      await toggleNote(tester);

      expect(find.byKey(_statusKey), findsOneWidget);
    });

    testWidgets('scegliere la causa spegne la riga del salvataggio', (
      tester,
    ) async {
      await showEditor(tester);
      await write(tester, 'Salvata');
      await save(tester);

      await choose(tester, ErrorCause.memo);

      expect(find.byKey(_statusKey), findsNothing);
    });
  });

  group('ReviewNoteEditor: errori', () {
    testWidgets('se il database dà errore lo dice e tiene il testo', (
      tester,
    ) async {
      repository.noteFailure = StateError('database non scrivibile');
      await showEditor(tester);
      await write(tester, 'Non deve perdersi');

      await save(tester);

      final status = tester.widget<Text>(find.byKey(_statusKey));
      expect(status.data, AppStrings.reviewNoteNotSaved);
      expect(fieldText(tester), 'Non deve perdersi');
      expect(saveButton(tester).onPressed, isNotNull);
      expect(repository.saved.single.note, isEmpty);
    });

    testWidgets('dopo un errore si può riprovare e riesce', (tester) async {
      repository.noteFailure = StateError('database non scrivibile');
      await showEditor(tester);
      await write(tester, 'Seconda volta');
      await save(tester);
      repository.noteFailure = null;

      await save(tester);

      final status = tester.widget<Text>(find.byKey(_statusKey));
      expect(status.data, AppStrings.reviewNoteSaved);
      expect(repository.saved.single.note, 'Seconda volta');
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('se la solve non esiste più dice che non è salvata', (
      tester,
    ) async {
      repository.saved.clear();
      await showEditor(tester);
      await write(tester, 'Nessuna solve');

      await save(tester);

      final status = tester.widget<Text>(find.byKey(_statusKey));
      expect(status.data, AppStrings.reviewNoteNotSaved);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('chiudere la schermata mentre scrive non dà errori', (
      tester,
    ) async {
      final gate = Completer<void>();
      repository.noteGate = gate;
      await showEditorInRoute(tester);
      await write(tester, 'Si chiude');
      await tester.tap(find.byKey(_saveKey));
      await tester.pump();

      Navigator.of(tester.element(find.byType(ReviewNoteEditor))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ReviewNoteEditor), findsNothing);
      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(repository.saved.single.note, 'Si chiude');
    });
  });
}
