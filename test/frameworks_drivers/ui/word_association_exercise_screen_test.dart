import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_screen.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

import '../../fixtures/fake_user_data_repository.dart';

final _wf = LetterPair('W', 'F');
final _aa = LetterPair('A', 'A');
final _bb = LetterPair('B', 'B');
final _ef = LetterPair('E', 'F');

const _toWord = AssociationDirection.pairToWord;
const _toPair = AssociationDirection.wordToPair;

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// L'esercizio nel [direction] con le [associations] date, su uno schermo
  /// alto. Con [settle] falso si ferma subito dopo la prima immagine, quando
  /// le associazioni non sono ancora lette. Con [theme] la schermata usa quel
  /// tema, senza il tema di prova di Material.
  Future<void> showExercise(
    WidgetTester tester,
    AssociationDirection direction, {
    WordAssociations? associations,
    bool settle = true,
    ThemeData? theme,
  }) async {
    repository.wordAssociations =
        associations ?? WordAssociations({_wf: 'Wi-Fi'});
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo: la prova guarda lo
        // stato di errore, senza timer in attesa.
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          theme: theme,
          home: WordAssociationExerciseScreen(direction: direction),
        ),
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

  /// Il testo della domanda in grande.
  String prompt(WidgetTester tester) {
    return tester.widget<Text>(find.byKey(associationExercisePromptKey)).data!;
  }

  /// Il testo di un widget con la [key].
  String textOf(WidgetTester tester, Key key) {
    return tester.widget<Text>(find.byKey(key)).data!;
  }

  /// Mostra la risposta e si valuta giusto.
  Future<void> answerRight(WidgetTester tester) async {
    await tapKey(tester, associationExerciseRevealKey);
    await tapKey(tester, associationExerciseRightKey);
  }

  group('WordAssociationExerciseScreen: lettura', () {
    testWidgets('prima della lettura mostra il caricamento', (tester) async {
      await showExercise(tester, _toWord, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(associationExercisePromptKey), findsNothing);
    });

    testWidgets('letto tutto toglie il caricamento e mostra la domanda', (
      tester,
    ) async {
      await showExercise(tester, _toWord);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(associationExercisePromptKey), findsOneWidget);
      expect(repository.wordAssociationsLoadCalls, 1);
    });

    testWidgets('il titolo è il nome del verso', (tester) async {
      await showExercise(tester, _toPair);

      expect(
        find.text(AppStrings.associationsExerciseDirection(_toPair)),
        findsOneWidget,
      );
    });

    testWidgets('se la lettura fallisce lo dice e offre di riprovare', (
      tester,
    ) async {
      repository.wordAssociationsFailure = const FormatException('rotto');

      await showExercise(tester, _toWord);

      expect(find.text(AppStrings.associationsUnavailable), findsOneWidget);
      expect(find.byKey(associationExerciseRetryKey), findsOneWidget);
      expect(find.byKey(associationExercisePromptKey), findsNothing);
    });

    testWidgets('riprovare rilegge e mostra la domanda', (tester) async {
      repository.wordAssociationsFailure = const FormatException('rotto');
      await showExercise(tester, _toWord);
      repository.wordAssociationsFailure = null;
      repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});

      await tapKey(tester, associationExerciseRetryKey);

      expect(find.text(AppStrings.associationsUnavailable), findsNothing);
      expect(prompt(tester), 'W F');
    });

    testWidgets('senza associazioni lo dice e non ha comandi', (tester) async {
      await showExercise(tester, _toWord, associations: WordAssociations.empty);

      expect(find.byKey(associationExerciseNoneKey), findsOneWidget);
      expect(find.text(AppStrings.associationsExerciseNone), findsOneWidget);
      expect(find.byKey(associationExercisePromptKey), findsNothing);
      expect(find.byKey(associationExerciseRevealKey), findsNothing);
      expect(find.byKey(associationExerciseRightKey), findsNothing);
      expect(find.byKey(associationExerciseWrongKey), findsNothing);
    });

    testWidgets("senza associazioni il punteggio c'è lo stesso", (
      tester,
    ) async {
      await showExercise(tester, _toPair, associations: WordAssociations.empty);

      expect(
        textOf(tester, associationExerciseScoreKey),
        AppStrings.associationsExerciseScore(0, 0),
      );
    });
  });

  group('WordAssociationExerciseScreen: dalla coppia alla parola', () {
    testWidgets('mostra la coppia e non ancora la parola', (tester) async {
      await showExercise(tester, _toWord);

      expect(prompt(tester), 'W F');
      expect(find.byKey(associationExerciseAnswerKey), findsNothing);
      expect(find.text('Wi-Fi'), findsNothing);
    });

    testWidgets('ha solo il pulsante per mostrare la parola', (tester) async {
      await showExercise(tester, _toWord);

      expect(
        find.text(AppStrings.associationsExerciseReveal(_toWord)),
        findsOneWidget,
      );
      expect(find.byKey(associationExerciseRightKey), findsNothing);
      expect(find.byKey(associationExerciseWrongKey), findsNothing);
    });

    testWidgets('mostrare la parola la fa comparire', (tester) async {
      await showExercise(tester, _toWord);

      await tapKey(tester, associationExerciseRevealKey);

      expect(textOf(tester, associationExerciseAnswerKey), 'Wi-Fi');
      expect(prompt(tester), 'W F');
    });

    testWidgets('mostrata la parola compaiono Sbagliato e Giusto', (
      tester,
    ) async {
      await showExercise(tester, _toWord);

      await tapKey(tester, associationExerciseRevealKey);

      expect(find.byKey(associationExerciseRevealKey), findsNothing);
      expect(find.text(AppStrings.associationsExerciseWrong), findsOneWidget);
      expect(find.text(AppStrings.associationsExerciseRight), findsOneWidget);
    });

    testWidgets('Giusto è verde e Sbagliato è rosso', (tester) async {
      await showExercise(tester, _toWord);
      await tapKey(tester, associationExerciseRevealKey);

      final theme = Theme.of(tester.element(find.byType(Scaffold)));
      final right = tester.widget<FilledButton>(
        find.byKey(associationExerciseRightKey),
      );
      final wrong = tester.widget<FilledButton>(
        find.byKey(associationExerciseWrongKey),
      );
      final success = theme.successColors;
      expect(right.style?.backgroundColor?.resolve({}), success.color);
      expect(right.style?.foregroundColor?.resolve({}), success.onColor);
      expect(
        wrong.style?.backgroundColor?.resolve({}),
        theme.colorScheme.errorContainer,
      );
      expect(wrong.style?.backgroundColor?.resolve({}), isNot(success.color));
    });

    testWidgets('il Giusto verde segue il tema scuro', (tester) async {
      await showExercise(tester, _toWord, theme: AppTheme.dark());
      await tapKey(tester, associationExerciseRevealKey);

      final right = tester.widget<FilledButton>(
        find.byKey(associationExerciseRightKey),
      );
      final dark = AppTheme.dark().successColors;
      expect(right.style?.backgroundColor?.resolve({}), dark.color);
      expect(right.style?.foregroundColor?.resolve({}), dark.onColor);
      expect(dark.color, isNot(AppTheme.light().successColors.color));
    });

    testWidgets('Giusto conta e porta alla domanda seguente', (tester) async {
      await showExercise(tester, _toWord);

      await answerRight(tester);

      expect(
        textOf(tester, associationExerciseScoreKey),
        AppStrings.associationsExerciseScore(1, 1),
      );
      expect(find.byKey(associationExerciseAnswerKey), findsNothing);
      expect(find.byKey(associationExerciseRevealKey), findsOneWidget);
    });

    testWidgets('Sbagliato conta una risposta e nessuna giusta', (
      tester,
    ) async {
      await showExercise(tester, _toWord);

      await tapKey(tester, associationExerciseRevealKey);
      await tapKey(tester, associationExerciseWrongKey);

      expect(textOf(tester, associationExerciseScoreKey), 'Giuste: 0 su 1');
    });

    testWidgets('il punteggio somma le risposte', (tester) async {
      await showExercise(tester, _toWord);

      await answerRight(tester);
      await tapKey(tester, associationExerciseRevealKey);
      await tapKey(tester, associationExerciseWrongKey);
      await answerRight(tester);

      expect(textOf(tester, associationExerciseScoreKey), 'Giuste: 2 su 3');
    });

    testWidgets('il punteggio sta sotto i comandi', (tester) async {
      await showExercise(tester, _toWord);

      final score = tester.getTopLeft(find.byKey(associationExerciseScoreKey));
      final reveal = tester.getTopLeft(
        find.byKey(associationExerciseRevealKey),
      );
      expect(score.dy, greaterThan(reveal.dy));
    });
  });

  group('WordAssociationExerciseScreen: le domande', () {
    final two = WordAssociations({_aa: 'Ape', _ef: 'Elefante'});

    testWidgets('chiede solo le coppie compilate', (tester) async {
      await showExercise(tester, _toWord, associations: two);
      final asked = <String>{};

      for (var i = 0; i < 6; i++) {
        asked.add(prompt(tester));
        await answerRight(tester);
      }

      expect(asked, {'A A', 'E F'});
    });

    testWidgets('non ripete due volte di fila la stessa coppia', (
      tester,
    ) async {
      await showExercise(tester, _toWord, associations: two);
      var previous = prompt(tester);

      for (var i = 0; i < 6; i++) {
        await answerRight(tester);
        final current = prompt(tester);
        expect(current, isNot(previous), reason: 'domanda ${i + 2}');
        previous = current;
      }
    });

    testWidgets('con una sola coppia compilata la ripete', (tester) async {
      await showExercise(tester, _toWord);

      await answerRight(tester);
      await answerRight(tester);

      expect(prompt(tester), 'W F');
      expect(textOf(tester, associationExerciseScoreKey), 'Giuste: 2 su 2');
    });

    testWidgets('dalla parola alla coppia chiede le parole compilate', (
      tester,
    ) async {
      await showExercise(tester, _toPair, associations: two);
      final asked = <String>{};

      for (var i = 0; i < 6; i++) {
        asked.add(prompt(tester));
        await answerRight(tester);
      }

      expect(asked, {'Ape', 'Elefante'});
    });
  });

  group('WordAssociationExerciseScreen: dalla parola alla coppia', () {
    testWidgets('mostra la parola e non ancora la coppia', (tester) async {
      await showExercise(tester, _toPair);

      expect(prompt(tester), 'Wi-Fi');
      expect(find.byKey(associationExerciseAnswerPairKey(0)), findsNothing);
      expect(find.text('W F'), findsNothing);
    });

    testWidgets('ha il pulsante per mostrare la coppia', (tester) async {
      await showExercise(tester, _toPair);

      expect(
        find.text(AppStrings.associationsExerciseReveal(_toPair)),
        findsOneWidget,
      );
    });

    testWidgets('mostrare la coppia la fa comparire', (tester) async {
      await showExercise(tester, _toPair);

      await tapKey(tester, associationExerciseRevealKey);

      expect(textOf(tester, associationExerciseAnswerPairKey(0)), 'W F');
      expect(find.byKey(associationExerciseAnswerPairKey(1)), findsNothing);
      expect(find.byKey(associationExerciseManyKey), findsNothing);
      expect(prompt(tester), 'Wi-Fi');
    });

    testWidgets('con la parola data a due coppie le mostra tutte e due', (
      tester,
    ) async {
      final doubled = WordAssociations({_aa: 'Ape', _bb: 'Ape'});
      await showExercise(tester, _toPair, associations: doubled);

      await tapKey(tester, associationExerciseRevealKey);

      expect(textOf(tester, associationExerciseAnswerPairKey(0)), 'A A');
      expect(textOf(tester, associationExerciseAnswerPairKey(1)), 'B B');
      expect(
        find.text(AppStrings.associationsExerciseManyPairs),
        findsOneWidget,
      );
    });

    testWidgets('la parola data a due coppie è una domanda sola', (
      tester,
    ) async {
      final doubled = WordAssociations({_aa: 'Ape', _bb: 'Ape'});
      await showExercise(tester, _toPair, associations: doubled);

      await answerRight(tester);

      expect(prompt(tester), 'Ape');
      expect(textOf(tester, associationExerciseScoreKey), 'Giuste: 1 su 1');
    });

    testWidgets("Giusto e Sbagliato contano come nell'altro verso", (
      tester,
    ) async {
      await showExercise(tester, _toPair);

      await answerRight(tester);
      await tapKey(tester, associationExerciseRevealKey);
      await tapKey(tester, associationExerciseWrongKey);

      expect(textOf(tester, associationExerciseScoreKey), 'Giuste: 1 su 2');
    });
  });

  group('WordAssociationExerciseScreen: una sola attività', () {
    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showExercise(tester, _toWord);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le sezioni né la connessione', (tester) async {
      await showExercise(tester, _toWord);

      for (final section in AppSections.all) {
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });
}
