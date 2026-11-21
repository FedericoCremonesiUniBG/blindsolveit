import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_table.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');
final _aa = LetterPair('A', 'A');

void main() {
  late FakeUserDataRepository repository;
  late FakeCubeConnection connection;

  setUp(() {
    repository = FakeUserDataRepository();
    connection = FakeCubeConnection();
  });

  /// La sezione (o [home]) con il deposito finto e il cubo finto, su uno
  /// schermo alto perché ci stia tutto. Con [settle] falso si ferma subito
  /// dopo la prima immagine, quando le associazioni non sono ancora lette.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const WordAssociationsScreen(),
    bool settle = true,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo: la prova guarda lo
        // stato di errore, senza timer in attesa.
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          cubeConnectionProvider.overrideWithValue(connection),
        ],
        child: MaterialApp(home: home),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// Sceglie la [pair] con i quattro passi: faccia e lettera della prima,
  /// faccia e lettera della seconda.
  Future<void> pick(WidgetTester tester, LetterPair pair) async {
    await tapKey(tester, associationFaceKey(0, pair.firstFace));
    await tapKey(tester, associationLetterKey(0, pair.first));
    await tapKey(tester, associationFaceKey(1, pair.secondFace));
    await tapKey(tester, associationLetterKey(1, pair.second));
  }

  Future<void> writeWord(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(associationWordKey), text);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) => tapKey(tester, associationSaveKey);

  /// Quello che c'è scritto nel campo della parola.
  String fieldText(WidgetTester tester) {
    final field = tester.widget<TextField>(find.byKey(associationWordKey));
    return field.controller!.text;
  }

  Finder count(int filled) {
    return find.text(AppStrings.associationsCount(filled, LetterPair.count));
  }

  bool isSelected(WidgetTester tester, Key key) {
    return tester.widget<ChoiceChip>(find.byKey(key)).selected;
  }

  group('WordAssociationsScreen: lettura', () {
    testWidgets('prima della lettura mostra il caricamento', (tester) async {
      await showScreen(tester, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(associationsCountKey), findsNothing);
    });

    testWidgets('letto tutto mostra il titolo e toglie il caricamento', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.sectionAssociations), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(repository.wordAssociationsLoadCalls, 1);
    });

    testWidgets('senza associazioni salvate parte con il conteggio a zero', (
      tester,
    ) async {
      await showScreen(tester);

      expect(count(0), findsOneWidget);
    });

    testWidgets('il conteggio dice le coppie già compilate', (tester) async {
      repository.wordAssociations = WordAssociations({
        _wf: 'Wi-Fi',
        _ef: 'Elefante',
      });

      await showScreen(tester);

      expect(count(2), findsOneWidget);
    });

    testWidgets('se la lettura fallisce lo dice e offre di riprovare', (
      tester,
    ) async {
      repository.wordAssociationsFailure = const FormatException('rotto');

      await showScreen(tester);

      expect(find.text(AppStrings.associationsUnavailable), findsOneWidget);
      expect(find.byKey(associationsRetryKey), findsOneWidget);
      expect(find.byKey(associationsCountKey), findsNothing);
    });

    testWidgets('riprovare rilegge e mostra la sezione', (tester) async {
      repository.wordAssociationsFailure = const FormatException('rotto');
      await showScreen(tester);
      repository.wordAssociationsFailure = null;
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});

      await tapKey(tester, associationsRetryKey);

      expect(find.text(AppStrings.associationsUnavailable), findsNothing);
      expect(count(1), findsOneWidget);
      expect(repository.wordAssociationsLoadCalls, 2);
    });
  });

  group('WordAssociationsScreen: scelta della coppia', () {
    testWidgets("all'inizio ci sono solo le sei facce di ogni lettera", (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.associationsFirst), findsOneWidget);
      expect(find.text(AppStrings.associationsSecond), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(12));
      for (final face in LetterFace.values) {
        expect(find.byKey(associationFaceKey(0, face)), findsOneWidget);
        expect(find.byKey(associationFaceKey(1, face)), findsOneWidget);
      }
      expect(find.byKey(associationWordKey), findsNothing);
    });

    testWidgets("le facce portano il nome con la prima e l'ultima lettera", (
      tester,
    ) async {
      await showScreen(tester);

      for (final label in ['A-D', 'E-H', 'I-L', 'M-P', 'Q-T', 'U-X']) {
        expect(find.text(label), findsNWidgets(2), reason: label);
      }
    });

    testWidgets('la faccia scelta mostra le sue quattro lettere', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));

      expect(find.byType(ChoiceChip), findsNWidgets(16));
      for (final letter in ['U', 'V', 'W', 'X']) {
        expect(find.byKey(associationLetterKey(0, letter)), findsOneWidget);
      }
      expect(find.byKey(associationLetterKey(1, 'U')), findsNothing);
    });

    testWidgets('la faccia e la lettera scelte risultano selezionate', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      final down = associationFaceKey(0, LetterFace.down);
      final up = associationFaceKey(0, LetterFace.up);
      expect(isSelected(tester, down), isTrue);
      expect(isSelected(tester, up), isFalse);
      expect(isSelected(tester, associationLetterKey(0, 'W')), isTrue);
      expect(isSelected(tester, associationLetterKey(0, 'X')), isFalse);
    });

    testWidgets("con una lettera sola il campo della parola non c'è", (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      expect(find.byKey(associationWordKey), findsNothing);
      expect(find.byKey(associationSaveKey), findsNothing);
    });

    testWidgets('con le due lettere compare la coppia e il campo', (
      tester,
    ) async {
      await showScreen(tester);

      await pick(tester, _wf);

      expect(find.byKey(associationPairKey), findsOneWidget);
      expect(find.text('W F'), findsOneWidget);
      expect(find.byKey(associationWordKey), findsOneWidget);
      expect(find.byKey(associationSaveKey), findsOneWidget);
      expect(find.text(AppStrings.associationsSave), findsOneWidget);
    });

    testWidgets('una coppia non compilata ha il campo vuoto', (tester) async {
      await showScreen(tester);

      await pick(tester, _wf);

      expect(fieldText(tester), isEmpty);
    });

    testWidgets('una coppia compilata mostra la sua parola', (tester) async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await showScreen(tester);

      await pick(tester, _wf);

      expect(fieldText(tester), 'Wi-Fi');
    });

    testWidgets('le due lettere possono essere uguali', (tester) async {
      await showScreen(tester);

      await pick(tester, _aa);

      expect(find.text('A A'), findsOneWidget);
      expect(find.byKey(associationWordKey), findsOneWidget);
    });

    testWidgets('cambiare una lettera cambia coppia e campo', (tester) async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await showScreen(tester);
      await pick(tester, _wf);

      await tapKey(tester, associationLetterKey(0, 'W'));
      await tapKey(tester, associationFaceKey(0, LetterFace.left));
      await tapKey(tester, associationLetterKey(0, 'E'));

      expect(find.text('E F'), findsOneWidget);
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('annullare una lettera nasconde il campo della parola', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await tapKey(tester, associationLetterKey(1, 'F'));

      expect(find.byKey(associationWordKey), findsNothing);
      expect(find.byKey(associationLetterKey(1, 'E')), findsOneWidget);
    });
  });

  group('WordAssociationsScreen: annullare la scelta', () {
    bool facesDisabled(WidgetTester tester, int position) {
      return LetterFace.values.every(
        (face) =>
            tester
                .widget<ChoiceChip>(
                  find.byKey(associationFaceKey(position, face)),
                )
                .onSelected ==
            null,
      );
    }

    bool facesEnabled(WidgetTester tester, int position) {
      return LetterFace.values.every(
        (face) =>
            tester
                .widget<ChoiceChip>(
                  find.byKey(associationFaceKey(position, face)),
                )
                .onSelected !=
            null,
      );
    }

    testWidgets('i bottoni non hanno la spunta', (tester) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
      expect(chips, isNotEmpty);
      expect(chips.every((chip) => chip.showCheckmark == false), isTrue);
    });

    testWidgets('toccare di nuovo la faccia scelta la annulla', (tester) async {
      await showScreen(tester);
      await tapKey(tester, associationFaceKey(0, LetterFace.down));

      await tapKey(tester, associationFaceKey(0, LetterFace.down));

      final face = associationFaceKey(0, LetterFace.down);
      expect(isSelected(tester, face), isFalse);
      expect(find.byType(ChoiceChip), findsNWidgets(12));
    });

    testWidgets('toccare di nuovo la lettera scelta la annulla', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await tapKey(tester, associationLetterKey(0, 'W'));

      expect(isSelected(tester, associationLetterKey(0, 'W')), isFalse);
      expect(find.byKey(associationWordKey), findsNothing);
      final face = associationFaceKey(0, LetterFace.down);
      expect(isSelected(tester, face), isTrue);
    });

    testWidgets('scelta la lettera le facce di quella riga sono spente', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      expect(facesDisabled(tester, 0), isTrue);
      expect(facesEnabled(tester, 1), isTrue);
    });

    testWidgets('con la sola faccia scelta le facce restano accese', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(0, LetterFace.down));

      expect(facesEnabled(tester, 0), isTrue);
    });

    testWidgets('toccare una faccia spenta non cambia niente', (tester) async {
      await showScreen(tester);
      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      await tapKey(tester, associationFaceKey(0, LetterFace.left));
      await tapKey(tester, associationFaceKey(0, LetterFace.down));

      final down = associationFaceKey(0, LetterFace.down);
      final left = associationFaceKey(0, LetterFace.left);
      expect(isSelected(tester, down), isTrue);
      expect(isSelected(tester, left), isFalse);
      expect(isSelected(tester, associationLetterKey(0, 'W')), isTrue);
    });

    testWidgets('annullata la lettera le facce tornano accese', (tester) async {
      await showScreen(tester);
      await tapKey(tester, associationFaceKey(0, LetterFace.down));
      await tapKey(tester, associationLetterKey(0, 'W'));

      await tapKey(tester, associationLetterKey(0, 'W'));

      expect(facesEnabled(tester, 0), isTrue);
    });

    testWidgets('Deselezionare le lettere è spento senza scelta', (
      tester,
    ) async {
      await showScreen(tester);

      final button = tester.widget<TextButton>(
        find.byKey(associationsDeselectKey),
      );
      expect(button.onPressed, isNull);
      expect(find.text(AppStrings.associationsDeselect), findsOneWidget);
    });

    testWidgets('con una faccia scelta Deselezionare è acceso', (tester) async {
      await showScreen(tester);

      await tapKey(tester, associationFaceKey(1, LetterFace.left));

      final button = tester.widget<TextButton>(
        find.byKey(associationsDeselectKey),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('Deselezionare annulla facce e lettere di tutte e due', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await tapKey(tester, associationsDeselectKey);

      expect(find.byType(ChoiceChip), findsNWidgets(12));
      expect(find.byKey(associationWordKey), findsNothing);
      expect(facesEnabled(tester, 0), isTrue);
      expect(facesEnabled(tester, 1), isTrue);
      final button = tester.widget<TextButton>(
        find.byKey(associationsDeselectKey),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('dopo il salvataggio Deselezionare riporta alla scelta', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);
      await writeWord(tester, 'Wi-Fi');
      await save(tester);

      await tapKey(tester, associationsDeselectKey);

      expect(find.byKey(associationWordKey), findsNothing);
      expect(find.byType(ChoiceChip), findsNWidgets(12));
      expect(count(1), findsOneWidget);
    });

    testWidgets("dopo Deselezionare si sceglie un'altra coppia", (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);
      await tapKey(tester, associationsDeselectKey);

      await pick(tester, _ef);

      expect(find.text('E F'), findsOneWidget);
      expect(fieldText(tester), isEmpty);
    });
  });

  group('WordAssociationsScreen: scrivere la parola', () {
    testWidgets('salvare scrive la parola e lo dice', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, 'Wi-Fi');
      await save(tester);

      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
      expect(repository.wordAssociationsSaveCalls, 1);
      expect(find.text(AppStrings.associationsSaved), findsOneWidget);
    });

    testWidgets('dopo il salvataggio il conteggio sale', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, 'Wi-Fi');
      await save(tester);

      expect(count(1), findsOneWidget);
      expect(count(0), findsNothing);
    });

    testWidgets('gli spazi in più si tolgono e il campo mostra il risultato', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, '  Wi   Fi ');
      await save(tester);

      expect(repository.wordAssociations.wordOf(_wf), 'Wi Fi');
      expect(fieldText(tester), 'Wi Fi');
    });

    testWidgets('il tasto Invio della tastiera salva', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, 'Wi-Fi');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(repository.wordAssociations.wordOf(_wf), 'Wi-Fi');
    });

    testWidgets('con il campo vuoto la parola si cancella', (tester) async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, '');
      await save(tester);

      expect(repository.wordAssociations.isFilled(_wf), isFalse);
      expect(find.text(AppStrings.associationsCleared), findsOneWidget);
      expect(count(0), findsOneWidget);
    });

    testWidgets("la parola nuova sostituisce quella che c'era", (tester) async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, 'Wifi');
      await save(tester);

      expect(repository.wordAssociations.wordOf(_wf), 'Wifi');
      expect(count(1), findsOneWidget);
    });

    testWidgets('il campo accetta al massimo 40 caratteri', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);

      await writeWord(tester, 'a' * 50);

      final field = tester.widget<TextField>(find.byKey(associationWordKey));
      expect(field.maxLength, WordAssociations.maxWordLength);
      expect(fieldText(tester), hasLength(WordAssociations.maxWordLength));
    });

    testWidgets('con il salvataggio che fallisce lo dice', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);
      repository.wordAssociationsFailure = StateError('database chiuso');

      await writeWord(tester, 'Wi-Fi');
      await save(tester);

      expect(find.text(AppStrings.associationsNotPersisted), findsOneWidget);
      expect(count(1), findsOneWidget);
      expect(fieldText(tester), 'Wi-Fi');
    });

    testWidgets('ogni coppia ha il suo campo', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);
      await writeWord(tester, 'Wi-Fi');

      await tapKey(tester, associationLetterKey(0, 'W'));
      await tapKey(tester, associationFaceKey(0, LetterFace.left));
      await tapKey(tester, associationLetterKey(0, 'E'));

      expect(fieldText(tester), isEmpty);
      await writeWord(tester, 'Elefante');
      await save(tester);
      expect(repository.wordAssociations.wordOf(_ef), 'Elefante');
      expect(repository.wordAssociations.isFilled(_wf), isFalse);
    });
  });

  group('WordAssociationsScreen: tabella', () {
    testWidgets('il pulsante apre la tabella di tutte le coppie', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationsTableOpenKey);

      expect(find.byType(WordAssociationsTable), findsOneWidget);
      expect(find.text(AppStrings.associationsTableTitle), findsOneWidget);
      expect(find.text(AppStrings.associationsTableHint), findsOneWidget);
    });

    testWidgets('la tabella mostra le parole salvate', (tester) async {
      repository.wordAssociations = WordAssociations({_aa: 'Ape'});
      await showScreen(tester);

      await tapKey(tester, associationsTableOpenKey);

      expect(
        find.descendant(
          of: find.byKey(associationCellKey(_aa)),
          matching: find.text('Ape'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('la tabella mostra anche la parola appena salvata', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _aa);
      await writeWord(tester, 'Ape');
      await save(tester);

      await tapKey(tester, associationsTableOpenKey);

      expect(find.text('Ape'), findsOneWidget);
    });

    testWidgets('toccare una cella sceglie la coppia e torna alla sezione', (
      tester,
    ) async {
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
      await showScreen(tester);
      await tapKey(tester, associationsTableOpenKey);

      final cell = find.byKey(associationCellKey(_wf));
      await tester.ensureVisible(cell);
      await tester.pumpAndSettle();
      await tester.tap(cell);
      await tester.pumpAndSettle();

      expect(find.byType(WordAssociationsTable), findsNothing);
      expect(find.text('W F'), findsOneWidget);
      expect(fieldText(tester), 'Wi-Fi');
      expect(isSelected(tester, associationLetterKey(0, 'W')), isTrue);
      expect(isSelected(tester, associationLetterKey(1, 'F')), isTrue);
    });

    testWidgets('tornare indietro senza toccare lascia la scelta', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _ef);
      await tapKey(tester, associationsTableOpenKey);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(WordAssociationsTable), findsNothing);
      expect(find.text('E F'), findsOneWidget);
    });

    testWidgets('la tabella non offre altre sezioni né il collegamento', (
      tester,
    ) async {
      await showScreen(tester);

      await tapKey(tester, associationsTableOpenKey);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });

  group('WordAssociationsScreen: esercizio', () {
    testWidgets('Esercitarsi apre la scelta del verso', (tester) async {
      await showScreen(tester);

      await tapKey(tester, associationsExerciseOpenKey);

      expect(find.byType(WordAssociationExerciseChoiceScreen), findsOneWidget);
      expect(find.text(AppStrings.associationsExerciseTitle), findsOneWidget);
    });

    testWidgets("l'esercizio ha un blocco a parte con titolo e spiegazione", (
      tester,
    ) async {
      await showScreen(tester);
      final section = find.byKey(associationsExerciseSectionKey);

      expect(section, findsOneWidget);
      expect(
        find.descendant(
          of: section,
          matching: find.text(AppStrings.associationsExerciseSection),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: section,
          matching: find.text(AppStrings.associationsExerciseSectionHint),
        ),
        findsOneWidget,
      );
    });

    testWidgets("Esercitarsi sta dentro il blocco dell'esercizio", (
      tester,
    ) async {
      await showScreen(tester);

      expect(
        find.descendant(
          of: find.byKey(associationsExerciseSectionKey),
          matching: find.byKey(associationsExerciseOpenKey),
        ),
        findsOneWidget,
      );
    });

    testWidgets("Tabella non sta nel blocco dell'esercizio", (tester) async {
      await showScreen(tester);

      expect(
        find.descendant(
          of: find.byKey(associationsExerciseSectionKey),
          matching: find.byKey(associationsTableOpenKey),
        ),
        findsNothing,
      );
    });

    testWidgets('il blocco sta sotto Deselezionare le lettere', (tester) async {
      await showScreen(tester);

      final deselectBottom = tester
          .getBottomLeft(find.byKey(associationsDeselectKey))
          .dy;
      final sectionTop = tester
          .getTopLeft(find.byKey(associationsExerciseSectionKey))
          .dy;

      expect(sectionTop, greaterThan(deselectBottom));
    });

    testWidgets('con la coppia scelta il blocco sta sotto il campo', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _wf);

      final editorBottom = tester
          .getBottomLeft(find.byKey(ValueKey('association-editor-$_wf')))
          .dy;
      final sectionTop = tester
          .getTopLeft(find.byKey(associationsExerciseSectionKey))
          .dy;

      expect(sectionTop, greaterThan(editorBottom));
    });

    testWidgets("una linea separa l'esercizio dal resto", (tester) async {
      await showScreen(tester);

      final divider = find.byType(Divider);
      final deselectBottom = tester
          .getBottomLeft(find.byKey(associationsDeselectKey))
          .dy;
      final sectionTop = tester
          .getTopLeft(find.byKey(associationsExerciseSectionKey))
          .dy;

      expect(divider, findsOneWidget);
      expect(tester.getTopLeft(divider).dy, greaterThan(deselectBottom));
      expect(tester.getTopLeft(divider).dy, lessThan(sectionTop));
    });

    testWidgets('il pulsante dice Esercitarsi', (tester) async {
      await showScreen(tester);

      expect(
        find.descendant(
          of: find.byKey(associationsExerciseOpenKey),
          matching: find.text(AppStrings.associationsExerciseOpen),
        ),
        findsOneWidget,
      );
    });

    testWidgets('tornando indietro la scelta della coppia resta', (
      tester,
    ) async {
      await showScreen(tester);
      await pick(tester, _ef);
      await tapKey(tester, associationsExerciseOpenKey);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(WordAssociationExerciseChoiceScreen), findsNothing);
      expect(find.text('E F'), findsOneWidget);
    });
  });

  group('WordAssociationsScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showScreen(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le altre sezioni né la connessione', (tester) async {
      await showScreen(tester);

      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionAssociations) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });

    testWidgets('non usa il cubo', (tester) async {
      await showScreen(tester);
      await pick(tester, _wf);
      await writeWord(tester, 'Wi-Fi');
      await save(tester);

      expect(connection.calls, isEmpty);
    });

    testWidgets('dalla schermata iniziale si apre la sezione', (tester) async {
      await showScreen(tester, home: const HomeScreen());

      await tester.tap(find.text(AppStrings.sectionAssociations));
      await tester.pumpAndSettle();

      expect(find.byType(WordAssociationsScreen), findsOneWidget);
      expect(count(0), findsOneWidget);
    });
  });
}
