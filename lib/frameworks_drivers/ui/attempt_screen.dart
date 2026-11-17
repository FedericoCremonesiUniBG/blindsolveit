import 'dart:async';

import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/live_cube_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_view_state.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// La schermata del tentativo cronometrato: dallo scramble al risultato.
///
/// Mostra la fase in cui si trova il tentativo (vedi [SessionPhase]): a riposo
/// il pulsante per cominciare, poi la richiesta di risolvere il cubo, lo
/// scramble con l'indicatore e la vista 3D, il cronometro in memo e in
/// esecuzione, l'attesa delle ultime mosse e il risultato. Un tocco sullo
/// schermo, in memo o in esecuzione, chiude il tentativo.
///
/// **Interruzioni.** Uscire dalla schermata o mandare l'app in secondo piano
/// interrompe il tentativo in corso: la schermata lo comunica al presenter, che
/// lo passa all'orchestratore. Non ha collegamenti ad altre sezioni né alla
/// schermata di connessione: per cominciare un'altra attività bisogna prima
/// chiudere questa (regola "una sola attività sulle mosse alla volta").
///
/// Fa eccezione il pulsante "Rivedi la solve" del risultato, che c'è solo a
/// tentativo finito e salvato e apre la revisione di quella solve: una
/// schermata di sola lettura, con una scena 3D sua, che non tocca il cubo.
class AttemptScreen extends ConsumerWidget {
  const AttemptScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(attemptPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionAttempt)),
      body: ScreenBody(
        child: loading.when(
          data: (presenter) => _AttemptView(presenter: presenter),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => const Padding(
            padding: EdgeInsets.all(AppSpacing.medium),
            child: Center(
              child: Text(
                AppStrings.attemptUnavailable,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Il corpo della schermata, pronto il presenter. Ascolta il ciclo di vita
/// dell'app e, alla chiusura, lascia il tentativo.
class _AttemptView extends StatefulWidget {
  const _AttemptView({required this.presenter});

  final AttemptPresenter presenter;

  @override
  State<_AttemptView> createState() => _AttemptViewState();
}

class _AttemptViewState extends State<_AttemptView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.presenter.leave();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      widget.presenter.interrupt(InterruptionReason.appInBackground);
    }
  }

  @override
  Widget build(BuildContext context) {
    final presenter = widget.presenter;
    return StreamBuilder<AttemptViewState>(
      stream: presenter.changes,
      initialData: presenter.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;
        return switch (state.phase) {
          SessionPhase.idle => _IdleBody(
            state: state,
            onStart: presenter.start,
            onOrientation: presenter.chooseOrientation,
          ),
          SessionPhase.needsSolvedConfirmation => _SolveBody(
            message: AppStrings.attemptConfirmSolved,
            onSolved: presenter.confirmSolved,
          ),
          SessionPhase.needsSolvedCube => _SolveBody(
            message: AppStrings.attemptNeedsSolved,
            onSolved: presenter.confirmSolved,
          ),
          SessionPhase.scrambleMistake => _SolveBody(
            message: AppStrings.attemptMistake,
            onSolved: presenter.confirmSolved,
          ),
          SessionPhase.scramble => _ScrambleBody(
            steps: state.scramble,
            corrections: state.corrections,
          ),
          SessionPhase.memo => _TimerBody(
            presenter: presenter,
            label: AppStrings.attemptMemo,
          ),
          SessionPhase.execution => _TimerBody(
            presenter: presenter,
            label: AppStrings.attemptExecution,
          ),
          SessionPhase.ending => const _EndingBody(),
          SessionPhase.finished => _ResultBody(
            state: state,
            onStart: presenter.start,
            onOrientation: presenter.chooseOrientation,
          ),
        };
      },
    );
  }
}

/// Un avviso in evidenza, per un'interruzione o un avvio rifiutato.
class _Notice extends StatelessWidget {
  const _Notice(this.text);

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

/// La scelta dell'orientamento del cubo per il prossimo tentativo: un elenco
/// delle 24 orientazioni, con lo standard in cima.
class _OrientationPicker extends StatelessWidget {
  const _OrientationPicker({required this.selected, required this.onChanged});

  final Orientation selected;
  final ValueChanged<Orientation> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(AppStrings.attemptOrientationLabel),
        DropdownButton<Orientation>(
          key: const ValueKey('attempt-orientation'),
          isExpanded: true,
          value: selected,
          items: [
            for (final orientation in orientationChoices)
              DropdownMenuItem(
                value: orientation,
                child: Text(orientationLabel(orientation)),
              ),
          ],
          onChanged: (orientation) {
            if (orientation != null) {
              onChanged(orientation);
            }
          },
        ),
      ],
    );
  }
}

/// A riposo: l'eventuale avviso, la scelta dell'orientamento e il pulsante per
/// cominciare.
class _IdleBody extends StatelessWidget {
  const _IdleBody({
    required this.state,
    required this.onStart,
    required this.onOrientation,
  });

  final AttemptViewState state;
  final VoidCallback onStart;
  final ValueChanged<Orientation> onOrientation;

  @override
  Widget build(BuildContext context) {
    final interruption = state.interruption;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (interruption != null) ...[
            _Notice(AppStrings.attemptInterruption(interruption)),
            const SizedBox(height: AppSpacing.small),
          ],
          if (state.cubeNotConnected) ...[
            const _Notice(AppStrings.attemptCubeNotConnected),
            const SizedBox(height: AppSpacing.small),
          ],
          const Text(AppStrings.attemptIdleHint),
          const SizedBox(height: AppSpacing.medium),
          _OrientationPicker(
            selected: state.orientation,
            onChanged: onOrientation,
          ),
          const SizedBox(height: AppSpacing.medium),
          FilledButton(
            onPressed: onStart,
            child: const Text(AppStrings.attemptStart),
          ),
        ],
      ),
    );
  }
}

/// L'app aspetta che il cubo sia risolto: il messaggio e il pulsante "Cubo
/// risolto", per dire che lo è anche se l'app non se ne accorge.
class _SolveBody extends StatelessWidget {
  const _SolveBody({required this.message, required this.onSolved});

  final String message;
  final VoidCallback onSolved;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message),
          const SizedBox(height: AppSpacing.medium),
          FilledButton(
            onPressed: onSolved,
            child: const Text(AppStrings.connectionSolved),
          ),
        ],
      ),
    );
  }
}

/// Lo scramble da eseguire, con l'indicatore e la vista 3D del cubo. Finché lo
/// scramble si calcola ([steps] è `null`) mostra l'attesa. Dopo una mossa
/// sbagliata ([corrections] non è vuota) mostra solo le correzioni, e lo
/// scramble riappare, dal punto raggiunto, quando sono eseguite.
class _ScrambleBody extends StatelessWidget {
  const _ScrambleBody({required this.steps, required this.corrections});

  final List<ScrambleStep>? steps;
  final List<String> corrections;

  @override
  Widget build(BuildContext context) {
    final steps = this.steps;
    final correcting = corrections.isNotEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            correcting
                ? AppStrings.attemptCorrectionHint
                : AppStrings.attemptScrambleHint,
          ),
          const SizedBox(height: AppSpacing.medium),
          if (correcting)
            _CorrectionList(corrections: corrections)
          else if (steps == null)
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: AppSpacing.small),
                Text(AppStrings.attemptScrambleLoading),
              ],
            )
          else
            _StepList(steps: steps),
          const SizedBox(height: AppSpacing.medium),
          const LiveCubeView(),
        ],
      ),
    );
  }
}

/// Le correzioni in fila, nell'ordine in cui vanno eseguite: la prima in
/// grassetto.
class _CorrectionList extends StatelessWidget {
  const _CorrectionList({required this.corrections});

  final List<String> corrections;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge;
    return Wrap(
      spacing: AppSpacing.small,
      runSpacing: AppSpacing.small,
      children: [
        for (var i = 0; i < corrections.length; i++)
          Chip(
            key: ValueKey('correction-step-$i'),
            label: Text(
              corrections[i],
              style: i == 0
                  ? base?.copyWith(fontWeight: FontWeight.bold)
                  : base,
            ),
          ),
      ],
    );
  }
}

/// I passi dello scramble in fila: quelli fatti barrati, quello da fare in
/// grassetto.
class _StepList extends StatelessWidget {
  const _StepList({required this.steps});

  final List<ScrambleStep> steps;

  @override
  Widget build(BuildContext context) {
    final current = steps.indexWhere(
      (step) => step.status != ScrambleMoveStatus.done,
    );
    final base = Theme.of(context).textTheme.titleLarge;
    return Wrap(
      spacing: AppSpacing.small,
      runSpacing: AppSpacing.small,
      children: [
        for (var i = 0; i < steps.length; i++)
          Chip(
            key: ValueKey('scramble-step-$i'),
            label: Text(
              steps[i].notation,
              style: switch (steps[i].status) {
                ScrambleMoveStatus.done => base?.copyWith(
                  decoration: TextDecoration.lineThrough,
                ),
                _ when i == current => base?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                _ => base,
              },
            ),
          ),
      ],
    );
  }
}

/// Memo ed esecuzione: il cronometro e la vista 3D. Un tocco in qualunque
/// punto chiude il tentativo.
class _TimerBody extends StatefulWidget {
  const _TimerBody({required this.presenter, required this.label});

  final AttemptPresenter presenter;

  /// La fase in corso, "Memo" o "Esecuzione".
  final String label;

  @override
  State<_TimerBody> createState() => _TimerBodyState();
}

class _TimerBodyState extends State<_TimerBody> {
  /// Ogni quanto il cronometro si ridisegna.
  static const _tick = Duration(milliseconds: 100);

  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(_tick, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.presenter.elapsed ?? Duration.zero;
    final textTheme = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.presenter.finish,
      child: SizedBox.expand(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.label,
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              Text(
                formatAttemptTime(elapsed, decimals: 1),
                key: const ValueKey('attempt-timer'),
                style: textTheme.displayLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.small),
              const Text(
                AppStrings.attemptFinishHint,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.medium),
              const LiveCubeView(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dopo il tocco: l'app aspetta le mosse arrivate in ritardo e salva.
class _EndingBody extends StatelessWidget {
  const _EndingBody();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: AppSpacing.medium),
          Text(AppStrings.attemptEnding),
        ],
      ),
    );
  }
}

/// Il tentativo finito: l'esito, i tempi e se è stato salvato.
class _ResultBody extends StatelessWidget {
  const _ResultBody({
    required this.state,
    required this.onStart,
    required this.onOrientation,
  });

  final AttemptViewState state;
  final VoidCallback onStart;
  final ValueChanged<Orientation> onOrientation;

  static String _outcomeLabel(Outcome outcome) => switch (outcome) {
    Outcome.success => AppStrings.attemptResultSuccess,
    Outcome.plusTwo => AppStrings.attemptResultPlusTwo,
    Outcome.dnf => AppStrings.attemptResultDnf,
  };

  @override
  Widget build(BuildContext context) {
    final result = state.result;
    final official = result?.officialTime;
    final savedId = state.savedAttemptId;
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (result != null) ...[
            Text(
              _outcomeLabel(result.outcome),
              style: textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            if (official != null) ...[
              const SizedBox(height: AppSpacing.small),
              _TimeRow(
                label: AppStrings.attemptTimeOfficial,
                time: official,
                style: textTheme.titleLarge,
              ),
            ],
            const SizedBox(height: AppSpacing.medium),
            _TimeRow(label: AppStrings.attemptTimeMemo, time: result.memoTime),
            _TimeRow(
              label: AppStrings.attemptTimeExecution,
              time: result.executionTime,
            ),
            _TimeRow(
              label: AppStrings.attemptTimeTotal,
              time: result.totalTime,
            ),
          ],
          const SizedBox(height: AppSpacing.medium),
          if (state.saveFailed)
            const _Notice(AppStrings.attemptNotSaved)
          else if (savedId != null) ...[
            const Text(AppStrings.attemptSaved, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.small),
            OutlinedButton(
              key: const ValueKey('attempt-review'),
              onPressed: () => SolveReviewScreen.open(context, savedId),
              child: const Text(AppStrings.attemptReview),
            ),
          ],
          const SizedBox(height: AppSpacing.medium),
          _OrientationPicker(
            selected: state.orientation,
            onChanged: onOrientation,
          ),
          const SizedBox(height: AppSpacing.medium),
          FilledButton(
            onPressed: onStart,
            child: const Text(AppStrings.attemptStart),
          ),
        ],
      ),
    );
  }
}

/// Una riga "etichetta e tempo".
///
/// L'etichetta può andare a capo, così con testi grandi la riga non esce
/// dallo spazio disponibile e il tempo resta sempre visibile.
class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.label, required this.time, this.style});

  final String label;
  final Duration time;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.small / 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppSpacing.small),
          Text(formatAttemptTime(time), style: style),
        ],
      ),
    );
  }
}
