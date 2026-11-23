import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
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
/// subito, in evidenza, "Giusto" (in verde) o "Sbagliato" (in rosso), poi
/// mette a confronto le mosse eseguite sul cubo e quelle salvate in app. Se
/// sbaglia le mosse può toglierle con "Cancellare le mosse" e rifarle senza
/// chiudere la domanda; se non le ricorda può rinunciare con "Rinunciare:
/// mostrare la soluzione", e la domanda conta come sbagliata. In fondo c'è il
/// punteggio dell'insieme di domande, "Giuste: x su y", che non si salva.
///
/// **Disposizione.** I comandi e il punteggio stanno in fondo allo schermo,
/// dove arriva il pollice, e la domanda con le mosse sta in alto: se lo
/// schermo è basso (il telefono girato) tutta la schermata scorre, senza
/// sforare. A domanda aperta la schermata dice come tenere il cubo e che cosa
/// eseguire; dopo la risposta restano il nome della voce, il verdetto e il
/// resoconto.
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

/// L'altezza minima del riquadro delle mosse eseguite, perché non cambi di
/// molto quando arrivano le prime mosse.
const _movesMinHeight = 160.0;

/// L'altezza dei pulsanti principali ("Controllare", "Prossima domanda"): lo
/// stesso dei pulsanti dell'esercizio sulle associazioni.
const _mainButtonHeight = 64.0;

/// La schermata: in alto la domanda (con le mosse eseguite o, dopo la risposta,
/// il verdetto e il resoconto), in fondo i comandi e il punteggio
/// dell'insieme di domande.
///
/// Le due parti stanno in una colonna che scorre e che almeno riempie lo
/// schermo, con le parti agli estremi: su uno schermo alto i comandi restano
/// in fondo, su uno basso tutto scorre insieme.
class _ExerciseView extends StatelessWidget {
  const _ExerciseView({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final entry = state.entry;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(
              0.0,
              constraints.maxHeight - 2 * AppSpacing.medium,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (entry == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.medium),
                  child: Text(
                    AppStrings.setupExerciseNone,
                    key: _noneKey,
                    textAlign: TextAlign.center,
                  ),
                )
              else if (state.isAnswered)
                _AnswerContent(state: state, entry: entry)
              else
                _QuestionContent(state: state, entry: entry),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (entry != null) ...[
                    if (state.isAnswered)
                      _AnswerCommands(presenter: presenter)
                    else
                      _QuestionCommands(state: state, presenter: presenter),
                    const SizedBox(height: AppSpacing.medium),
                  ],
                  const Divider(),
                  Text(
                    AppStrings.setupExerciseScore(
                      state.correct,
                      state.answered,
                    ),
                    key: _scoreKey,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Il nome della voce chiesta, in grande, al centro.
class _EntryLabel extends StatelessWidget {
  const _EntryLabel(this.entry);

  final SetupMovesEntry entry;

  @override
  Widget build(BuildContext context) {
    return Text(
      AppStrings.setupExerciseLabel(entry),
      key: _questionKey,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineMedium,
    );
  }
}

/// La parte alta a domanda aperta: l'avviso se il cubo non è connesso, come
/// tenere il cubo, che cosa eseguire, il nome della voce e il riquadro con le
/// mosse eseguite finora.
class _QuestionContent extends StatelessWidget {
  const _QuestionContent({required this.state, required this.entry});

  final SetupMovesExerciseViewState state;
  final SetupMovesEntry entry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!state.cubeConnected) ...[
          const _Notice(
            AppStrings.setupExerciseCubeNotConnected,
            key: _noticeKey,
          ),
          const SizedBox(height: AppSpacing.medium),
        ],
        Text(
          AppStrings.setupExerciseHold(orientationLabel(state.orientation)),
          key: _holdKey,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          AppStrings.setupExercisePrompt(state.category),
          key: _promptKey,
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge,
        ),
        _EntryLabel(entry),
        const SizedBox(height: AppSpacing.large),
        _Moves(state),
      ],
    );
  }
}

/// Il riquadro con il conto delle mosse eseguite e le mosse stesse, oppure,
/// finché non ne è arrivata nessuna, l'invito a eseguirle.
class _Moves extends StatelessWidget {
  const _Moves(this.state);

  final SetupMovesExerciseViewState state;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final hasMoves = state.performedCount > 0;
    return Card(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _movesMinHeight),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                AppStrings.setupExerciseMoveCount(state.performedCount),
                key: _countKey,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.small),
              if (hasMoves)
                Text(
                  state.performed,
                  key: _performedKey,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                )
              else
                Text(
                  AppStrings.setupExerciseWaiting,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// I comandi a domanda aperta: "Controllare" in grande, poi "Cancellare le
/// mosse" e "Rinunciare: mostrare la soluzione", che pesano sempre meno.
/// "Controllare" e "Cancellare le mosse" sono spenti finché non è arrivata
/// nessuna mossa; "Rinunciare" è sempre acceso.
class _QuestionCommands extends StatelessWidget {
  const _QuestionCommands({required this.state, required this.presenter});

  final SetupMovesExerciseViewState state;
  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    final hasMoves = state.performedCount > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: _checkKey,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(_mainButtonHeight),
          ),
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

/// La parte alta dopo la risposta: il nome della voce, il verdetto in
/// evidenza e il resoconto con le mosse eseguite sul cubo e quelle salvate in
/// app, con la nota sulla convenzione (solo se serve).
class _AnswerContent extends StatelessWidget {
  const _AnswerContent({required this.state, required this.entry});

  final SetupMovesExerciseViewState state;
  final SetupMovesEntry entry;

  @override
  Widget build(BuildContext context) {
    final outcome = state.outcome;
    final report = state.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EntryLabel(entry),
        const SizedBox(height: AppSpacing.medium),
        if (outcome != null) _Verdict(outcome),
        if (report != null) ...[
          const SizedBox(height: AppSpacing.medium),
          _Report(report),
        ],
      ],
    );
  }
}

/// Il comando dopo la risposta: "Prossima domanda", in grande.
class _AnswerCommands extends StatelessWidget {
  const _AnswerCommands({required this.presenter});

  final SetupMovesExercisePresenter presenter;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: _nextKey,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(_mainButtonHeight),
      ),
      onPressed: presenter.next,
      child: const Text(AppStrings.setupExerciseNext),
    );
  }
}

/// Il verdetto, in evidenza: verde per giusto, rosso per sbagliato o per la
/// soluzione mostrata.
class _Verdict extends StatelessWidget {
  const _Verdict(this.outcome);

  final ExerciseOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final success = theme.successColors;
    final right = outcome.isRight;
    final background = right ? success.container : colors.errorContainer;
    final foreground = right ? success.onContainer : colors.onErrorContainer;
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
                style: theme.textTheme.titleLarge?.copyWith(color: foreground),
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
/// In fondo, solo quando le due liste coincidono ma si scrivono diverse, la
/// nota sulla convenzione, in piccolo e con il colore più chiaro del testo
/// secondario: spiega, ma non deve distrarre dal resto.
class _Report extends StatelessWidget {
  const _Report(this.report);

  final ExerciseReport report;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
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
          Text(
            AppStrings.setupExerciseConvention,
            key: _conventionKey,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
