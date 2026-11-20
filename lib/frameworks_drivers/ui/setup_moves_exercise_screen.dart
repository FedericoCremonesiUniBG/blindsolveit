import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_view_state.dart';

// Le chiavi dei pezzi della schermata, per ritrovarli nei test.
const _scoreKey = ValueKey('setup-exercise-score');
const _questionKey = ValueKey('setup-exercise-question');
const _noticeKey = ValueKey('setup-exercise-cube-notice');
const _holdKey = ValueKey('setup-exercise-hold');
const _countKey = ValueKey('setup-exercise-count');
const _performedKey = ValueKey('setup-exercise-performed');
const _checkKey = ValueKey('setup-exercise-check');
const _retryKey = ValueKey('setup-exercise-retry');
const _revealKey = ValueKey('setup-exercise-reveal');
const _resultKey = ValueKey('setup-exercise-result');
const _expectedKey = ValueKey('setup-exercise-expected');
const _nextKey = ValueKey('setup-exercise-next');
const _noneKey = ValueKey('setup-exercise-none');

/// La chiave di una riga delle mosse in uso, in numero [index] da 0.
ValueKey<String> setupExerciseExpectedLineKey(int index) =>
    ValueKey('setup-exercise-expected-$index');

/// L'esercizio sulle setup moves e sugli algoritmi, con una sola modalità: si
/// eseguono le mosse sul cubo e l'app controlla che coincidano con quelle in
/// uso.
///
/// Mostra il nome di una voce ("Spigoli, lettera L") e, man mano che arrivano
/// dal cubo, le mosse eseguite. L'utente le esegue con il cubo in mano, come
/// nella solve, e tocca "Controllare": la schermata dice se coincidono con
/// quelle in uso e le mostra. Le voci con alternative (le scorciatoie di una
/// lettera, la parità) sono una domanda sola e vale qualunque alternativa:
/// l'utente fa quella che preferisce. Se sbaglia le mosse può rifarle con
/// "Ricominciare" senza chiudere la domanda; se non le ricorda può mostrarle,
/// e la domanda conta come sbagliata. Sopra le domande c'è il punteggio della
/// sessione, che non si salva.
///
/// **Una sola attività sulle mosse alla volta.** L'esercizio si apre dalla
/// sezione delle setup moves e degli algoritmi e usa il cubo connesso: non ha
/// barra in basso, menu né collegamenti ad altre sezioni o alla schermata di
/// connessione, quindi per fare altro (anche per connettere il cubo) bisogna
/// uscire. Uscire chiude l'esercizio.
class SetupMovesExerciseScreen extends ConsumerWidget {
  const SetupMovesExerciseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presenter = ref.watch(setupMovesExercisePresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.setupExerciseTitle)),
      body: ScreenBody(
        child: StreamBuilder<SetupMovesExerciseViewState>(
          stream: presenter.changes,
          initialData: presenter.state,
          builder: (context, snapshot) =>
              _ExerciseView(state: snapshot.requireData, presenter: presenter),
        ),
      ),
    );
  }
}

/// Un avviso in evidenza, per il cubo non connesso. Come quello della
/// trascrizione.
class _Notice extends StatelessWidget {
  const _Notice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Text(text, style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }
}

/// La schermata: il punteggio, la domanda con le mosse eseguite e, secondo che
/// abbia avuto risposta o no, i comandi per controllare oppure l'esito con la
/// domanda seguente.
class _ExerciseView extends StatelessWidget {
  const _ExerciseView({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final entry = state.entry;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.setupExerciseScore(state.correct, state.answered),
            key: _scoreKey,
          ),
          const SizedBox(height: AppSpacing.medium),
          if (entry == null)
            const Text(AppStrings.setupExerciseNone, key: _noneKey)
          else ...[
            if (!state.cubeConnected && !state.isAnswered) ...[
              const _Notice(
                AppStrings.setupExerciseCubeNotConnected,
                key: _noticeKey,
              ),
              const SizedBox(height: AppSpacing.small),
            ],
            Text(
              AppStrings.setupExerciseHold(orientationLabel(state.orientation)),
              key: _holdKey,
            ),
            const SizedBox(height: AppSpacing.small),
            const Text(AppStrings.setupExercisePrompt),
            Text(
              AppStrings.setupExerciseLabel(entry),
              key: _questionKey,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.medium),
            if (state.isAnswered)
              _Answer(state: state, presenter: presenter)
            else
              _Question(state: state, presenter: presenter),
          ],
        ],
      ),
    );
  }
}

/// La domanda aperta: le mosse eseguite finora e i comandi. "Controllare" e
/// "Ricominciare" sono spenti finché non è arrivata nessuna mossa.
class _Question extends StatelessWidget {
  const _Question({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final hasMoves = state.performedCount > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.setupExerciseMoveCount(state.performedCount),
                  key: _countKey,
                ),
                if (hasMoves)
                  Text(
                    state.performed,
                    key: _performedKey,
                    style: Theme.of(context).textTheme.titleLarge,
                  )
                else
                  const Text(AppStrings.setupExerciseWaiting),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          key: _checkKey,
          onPressed: hasMoves ? presenter.check : null,
          child: const Text(AppStrings.setupExerciseCheck),
        ),
        const SizedBox(height: AppSpacing.small),
        OutlinedButton(
          key: _retryKey,
          onPressed: hasMoves ? presenter.retry : null,
          child: const Text(AppStrings.setupExerciseRetry),
        ),
        TextButton(
          key: _revealKey,
          onPressed: presenter.reveal,
          child: const Text(AppStrings.setupExerciseReveal),
        ),
      ],
    );
  }
}

/// La domanda chiusa: l'esito, le mosse eseguite (se ce ne sono), le mosse in
/// uso (una riga per alternativa) e "Prossima domanda".
class _Answer extends StatelessWidget {
  const _Answer({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outcome = state.outcome;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outcome != null)
          Text(
            AppStrings.setupExerciseResult(outcome),
            key: _resultKey,
            style: textTheme.titleMedium,
          ),
        if (state.performedCount > 0) ...[
          const SizedBox(height: AppSpacing.small),
          Text(
            AppStrings.setupExercisePerformed(state.performed),
            key: _performedKey,
          ),
        ],
        const SizedBox(height: AppSpacing.small),
        Text(
          AppStrings.setupExerciseHeading(state.expected.length),
          key: _expectedKey,
        ),
        for (var i = 0; i < state.expected.length; i++)
          Text(
            state.expected[i],
            key: setupExerciseExpectedLineKey(i),
            style: textTheme.titleMedium,
          ),
        const SizedBox(height: AppSpacing.medium),
        FilledButton(
          key: _nextKey,
          onPressed: presenter.next,
          child: const Text(AppStrings.setupExerciseNext),
        ),
      ],
    );
  }
}
