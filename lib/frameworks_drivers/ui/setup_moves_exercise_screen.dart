import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

// Le chiavi dei pezzi della schermata, per ritrovarli nei test.
const _scoreKey = ValueKey('setup-exercise-score');
const _questionKey = ValueKey('setup-exercise-question');
const _noticeKey = ValueKey('setup-exercise-cube-notice');
const _holdKey = ValueKey('setup-exercise-hold');
const _promptKey = ValueKey('setup-exercise-prompt');
const _countKey = ValueKey('setup-exercise-count');
const _performedKey = ValueKey('setup-exercise-performed');
const _checkKey = ValueKey('setup-exercise-check');
const _retryKey = ValueKey('setup-exercise-retry');
const _revealKey = ValueKey('setup-exercise-reveal');
const _resultKey = ValueKey('setup-exercise-result');
const _performedHeadingKey = ValueKey('setup-exercise-performed-heading');
const _noPerformedKey = ValueKey('setup-exercise-no-performed');
const _savedHeadingKey = ValueKey('setup-exercise-saved-heading');
const _conventionKey = ValueKey('setup-exercise-convention');
const _nextKey = ValueKey('setup-exercise-next');
const _noneKey = ValueKey('setup-exercise-none');

/// La chiave di una riga delle mosse eseguite sul cubo nel resoconto, in
/// numero [index] da 0.
ValueKey<String> setupExercisePerformedLineKey(int index) =>
    ValueKey('setup-exercise-performed-line-$index');

/// La chiave di una riga delle mosse salvate in app nel resoconto: [group] è
/// il modo accettato (da 0) e [index] la riga dentro il modo (da 0).
ValueKey<String> setupExerciseSavedLineKey(int group, int index) =>
    ValueKey('setup-exercise-saved-line-$group-$index');

/// L'esercizio sulle setup moves e sugli algoritmi di un ambito (spigoli,
/// angoli o soli algoritmi): si eseguono le mosse sul cubo e l'app controlla
/// che coincidano con quelle in uso.
///
/// Mostra il nome di una voce ("Spigoli, lettera L") e, man mano che arrivano
/// dal cubo, le mosse eseguite. Per una lettera si esegue lo scambio intero
/// (setup, algoritmo e annullamento del setup, oppure una scorciatoia), così
/// il cubo resta circa risolto; per i soli algoritmi, l'algoritmo da solo.
/// L'utente tocca "Controllare" quando ha finito e la schermata gli dice
/// subito, in evidenza, "Giusto" o "Sbagliato", poi mette a confronto le mosse
/// eseguite sul cubo e quelle salvate in app. Se sbaglia le mosse può rifarle
/// con "Ricominciare" senza chiudere la domanda; se non le ricorda può
/// mostrarle, e la domanda conta come sbagliata. In fondo c'è il punteggio
/// dell'insieme di domande, "Giuste: x su y", che non si salva.
///
/// **Una sola attività sulle mosse alla volta.** L'esercizio si apre dalla
/// scelta dell'ambito, a sua volta aperta dalla sezione delle setup moves e
/// degli algoritmi, e usa il cubo connesso: non ha barra in basso, menu né
/// collegamenti ad altre sezioni o alla schermata di connessione, quindi per
/// fare altro (anche per connettere il cubo) bisogna uscire. Uscire chiude
/// l'esercizio.
class SetupMovesExerciseScreen extends ConsumerWidget {
  const SetupMovesExerciseScreen({required this.category, super.key});

  /// L'ambito esercitato.
  final ExerciseCategory category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presenter = ref.watch(setupMovesExercisePresenterProvider(category));
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.setupExerciseScreenTitle(category)),
      ),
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

/// La schermata: la domanda con le mosse eseguite e, secondo che abbia avuto
/// risposta o no, i comandi per controllare oppure l'esito con il resoconto e
/// la domanda seguente. In fondo, il punteggio dell'insieme di domande.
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
            Text(
              AppStrings.setupExercisePrompt(state.category),
              key: _promptKey,
            ),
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
          const SizedBox(height: AppSpacing.large),
          const Divider(),
          Text(
            AppStrings.setupExerciseScore(state.correct, state.answered),
            key: _scoreKey,
            style: Theme.of(context).textTheme.titleMedium,
          ),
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

/// La domanda chiusa: il verdetto in evidenza, il resoconto con le mosse
/// eseguite sul cubo e quelle salvate in app, la nota sulla convenzione (solo
/// se serve) e "Prossima domanda".
class _Answer extends StatelessWidget {
  const _Answer({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final outcome = state.outcome;
    final report = state.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outcome != null) _Verdict(outcome),
        if (report != null) ...[
          const SizedBox(height: AppSpacing.medium),
          _Report(report),
        ],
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

/// Il verdetto, in evidenza: verde per giusto, rosso per sbagliato o per le
/// mosse mostrate.
class _Verdict extends StatelessWidget {
  const _Verdict(this.outcome);

  final ExerciseOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final right = outcome.isRight;
    final background = right ? colors.primaryContainer : colors.errorContainer;
    final foreground = right
        ? colors.onPrimaryContainer
        : colors.onErrorContainer;
    return Card(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Row(
          children: [
            Icon(right ? Icons.check_circle : Icons.cancel, color: foreground),
            const SizedBox(width: AppSpacing.small),
            Expanded(
              child: Text(
                AppStrings.setupExerciseResult(outcome),
                key: _resultKey,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Il resoconto: le mosse eseguite sul cubo e le mosse salvate in app, una
/// riga per parte (setup, algoritmo, undo setup) quando le mosse sono divise.
class _Report extends StatelessWidget {
  const _Report(this.report);

  final ExerciseReport report;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.setupExercisePerformedHeading,
          key: _performedHeadingKey,
          style: textTheme.titleMedium,
        ),
        if (report.performed.isEmpty)
          const Text(
            AppStrings.setupExerciseNoMovesPerformed,
            key: _noPerformedKey,
          )
        else
          for (var i = 0; i < report.performed.length; i++)
            Text(
              AppStrings.setupExerciseLine(
                report.performed[i].part,
                report.performed[i].text,
              ),
              key: setupExercisePerformedLineKey(i),
            ),
        const SizedBox(height: AppSpacing.medium),
        Text(
          AppStrings.setupExerciseSavedHeading(report.saved.length),
          key: _savedHeadingKey,
          style: textTheme.titleMedium,
        ),
        for (var group = 0; group < report.saved.length; group++) ...[
          if (group > 0) const Divider(),
          for (var i = 0; i < report.saved[group].length; i++)
            Text(
              AppStrings.setupExerciseLine(
                report.saved[group][i].part,
                report.saved[group][i].text,
              ),
              key: setupExerciseSavedLineKey(group, i),
            ),
        ],
        if (report.otherConvention) ...[
          const SizedBox(height: AppSpacing.medium),
          const Text(AppStrings.setupExerciseConvention, key: _conventionKey),
        ],
      ],
    );
  }
}
