import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/word_association_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

// Le chiavi dei pezzi della schermata, per ritrovarli nei test.
const associationExercisePromptKey = ValueKey('association-exercise-prompt');
const associationExerciseAnswerKey = ValueKey('association-exercise-answer');
const associationExerciseManyKey = ValueKey('association-exercise-many');
const associationExerciseNoneKey = ValueKey('association-exercise-none');
const associationExerciseRevealKey = ValueKey('association-exercise-reveal');
const associationExerciseRightKey = ValueKey('association-exercise-right');
const associationExerciseWrongKey = ValueKey('association-exercise-wrong');
const associationExerciseScoreKey = ValueKey('association-exercise-score');
const associationExerciseRetryKey = ValueKey('association-exercise-retry');

/// La chiave di una coppia della risposta nel verso dalla parola alla
/// coppia, in numero [index] da 0.
ValueKey<String> associationExerciseAnswerPairKey(int index) =>
    ValueKey('association-exercise-answer-pair-$index');

/// L'esercizio sulle associazioni tra coppie di lettere e parole, in uno dei
/// due versi.
///
/// Mostra la domanda in grande (la coppia di lettere o la parola) e un solo
/// pulsante, "Mostrare la parola" o "Mostrare la coppia". Mostrata la
/// risposta, l'utente si valuta da solo con "Sbagliato" o "Giusto" e passa
/// subito alla domanda seguente. In fondo c'è il punteggio dell'insieme di
/// domande, "Giuste: x su y", che non si salva. Si chiedono solo le coppie
/// compilate: senza nessuna associazione la schermata lo dice.
///
/// Come le altre schermate delle sezioni non ha barra in basso né
/// collegamenti ad altre sezioni o alla schermata di connessione, e non usa il
/// cubo. Uscire chiude l'esercizio.
class WordAssociationExerciseScreen extends ConsumerWidget {
  const WordAssociationExerciseScreen({required this.direction, super.key});

  /// Il verso esercitato.
  final AssociationDirection direction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(
      wordAssociationExercisePresenterProvider(direction),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.associationsExerciseDirection(direction)),
      ),
      body: ScreenBody(
        child: loading.when(
          data: (presenter) => StreamBuilder<WordAssociationExerciseViewState>(
            stream: presenter.changes,
            initialData: presenter.state,
            builder: (context, snapshot) =>
                _Exercise(state: snapshot.requireData, presenter: presenter),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.medium),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    AppStrings.associationsUnavailable,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.medium),
                  FilledButton(
                    key: associationExerciseRetryKey,
                    onPressed: () =>
                        ref.invalidate(wordAssociationManagerProvider),
                    child: const Text(AppStrings.associationsRetry),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La schermata con le associazioni già lette: la domanda al centro, i
/// comandi sotto e in fondo il punteggio.
class _Exercise extends StatelessWidget {
  const _Exercise({required this.state, required this.presenter});

  final WordAssociationExerciseViewState state;
  final WordAssociationExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final question = state.question;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: question == null
                  ? const Text(
                      AppStrings.associationsExerciseNone,
                      key: associationExerciseNoneKey,
                      textAlign: TextAlign.center,
                    )
                  : SingleChildScrollView(
                      child: _Question(question: question, state: state),
                    ),
            ),
          ),
          if (question != null) ...[
            _Commands(state: state, presenter: presenter),
            const SizedBox(height: AppSpacing.medium),
          ],
          const Divider(),
          Text(
            AppStrings.associationsExerciseScore(state.correct, state.answered),
            key: associationExerciseScoreKey,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

/// La domanda in grande e, se la risposta è mostrata, la risposta sotto.
class _Question extends StatelessWidget {
  const _Question({required this.question, required this.state});

  final AssociationQuestion question;
  final WordAssociationExerciseViewState state;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final pairToWord = question.direction == AssociationDirection.pairToWord;
    final big = textTheme.displayMedium;
    final medium = textTheme.headlineMedium;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          pairToWord
              ? AppStrings.associationsPair(question.pair)
              : question.word,
          key: associationExercisePromptKey,
          textAlign: TextAlign.center,
          style: pairToWord ? big : medium,
        ),
        if (state.isRevealed) ...[
          const SizedBox(height: AppSpacing.large),
          if (pairToWord)
            Text(
              question.word,
              key: associationExerciseAnswerKey,
              textAlign: TextAlign.center,
              style: medium?.copyWith(color: colors.primary),
            )
          else ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.large,
              runSpacing: AppSpacing.small,
              children: [
                for (var i = 0; i < question.pairs.length; i++)
                  Text(
                    AppStrings.associationsPair(question.pairs[i]),
                    key: associationExerciseAnswerPairKey(i),
                    style: big?.copyWith(color: colors.primary),
                  ),
              ],
            ),
            if (question.pairs.length > 1) ...[
              const SizedBox(height: AppSpacing.small),
              Text(
                AppStrings.associationsExerciseManyPairs,
                key: associationExerciseManyKey,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ],
    );
  }
}

/// I comandi: "Mostrare" finché la risposta è nascosta, poi "Sbagliato" (in
/// rosso) e "Giusto" (in verde) per valutarsi.
class _Commands extends StatelessWidget {
  const _Commands({required this.state, required this.presenter});

  final WordAssociationExerciseViewState state;
  final WordAssociationExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final success = theme.successColors;
    if (!state.isRevealed) {
      return FilledButton(
        key: associationExerciseRevealKey,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
        onPressed: presenter.reveal,
        child: Text(AppStrings.associationsExerciseReveal(state.direction)),
      );
    }
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            key: associationExerciseWrongKey,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 64),
              backgroundColor: colors.errorContainer,
              foregroundColor: colors.onErrorContainer,
            ),
            onPressed: presenter.markWrong,
            child: const Text(AppStrings.associationsExerciseWrong),
          ),
        ),
        const SizedBox(width: AppSpacing.small),
        Expanded(
          child: FilledButton(
            key: associationExerciseRightKey,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 64),
              backgroundColor: success.color,
              foregroundColor: success.onColor,
            ),
            onPressed: presenter.markRight,
            child: const Text(AppStrings.associationsExerciseRight),
          ),
        ),
      ],
    );
  }
}
