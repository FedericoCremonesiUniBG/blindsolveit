import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_example.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica_parts.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_scramble_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_setup_moves_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

// Le repliche delle zone del tentativo, dello storico e della revisione (card
// #77): gli stessi componenti delle schermate vere, con i dati di
// `OverviewExample`.

/// La replica della [zone] del tentativo cronometrato.
Widget attemptZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.attemptOrientation => const _AttemptOrientation(),
  OverviewZone.attemptStart => FilledButton(
    onPressed: noAction,
    child: const Text(AppStrings.attemptStart),
  ),
  OverviewZone.attemptScramble => const _AttemptScramble(),
  OverviewZone.attemptMemoExecution => const _AttemptTimer(),
  OverviewZone.attemptResult => const _AttemptResult(),
  _ => wrongZone(zone),
};

/// La replica della [zone] dello storico delle solve.
Widget historyZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.historyList => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _HistoryEntry(solve: OverviewExample.successSolve),
      _HistoryEntry(solve: OverviewExample.plusTwoSolve),
    ],
  ),
  OverviewZone.historyEntry => _HistoryEntry(solve: OverviewExample.dnfSolve),
  OverviewZone.historyOpen => _HistoryEntry(
    solve: OverviewExample.successSolve,
    selected: true,
  ),
  _ => wrongZone(zone),
};

/// La replica della [zone] della revisione di una solve.
Widget reviewZoneReplica(OverviewZone zone) => switch (zone) {
  OverviewZone.reviewHeader => const _ReviewHeader(),
  OverviewZone.reviewReplay => const _ReviewReplay(),
  OverviewZone.reviewSections => const _ReviewSections(),
  OverviewZone.reviewNote => const _ReviewNote(),
  _ => wrongZone(zone),
};

/// L'invito all'inizio e la scelta dell'orientamento: le vere rotelle, con
/// lo standard scelto. Le repliche non si toccano, quindi non si muovono.
class _AttemptOrientation extends StatelessWidget {
  const _AttemptOrientation();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.attemptIdleHint),
        const SizedBox(height: AppSpacing.medium),
        OrientationWheels(
          label: AppStrings.attemptOrientationLabel,
          selected: Orientation.standard,
          onChanged: (_) {},
        ),
      ],
    );
  }
}

/// Lo scramble a metà: i passi fatti barrati e quello da fare in grassetto.
class _AttemptScramble extends StatelessWidget {
  const _AttemptScramble();

  @override
  Widget build(BuildContext context) {
    const steps = OverviewExample.scrambleSteps;
    final current = steps.indexWhere(
      (step) => step.status != ScrambleMoveStatus.done,
    );
    final base = Theme.of(context).textTheme.titleLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.attemptScrambleHint),
        const SizedBox(height: AppSpacing.medium),
        Wrap(
          spacing: AppSpacing.small,
          runSpacing: AppSpacing.small,
          children: [
            for (var i = 0; i < steps.length; i++)
              Chip(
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
        ),
      ],
    );
  }
}

/// Il cronometro in memo, con l'invito a toccare, il cubo in 3D e i comandi
/// per girarne la vista.
class _AttemptTimer extends StatelessWidget {
  const _AttemptTimer();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.attemptMemo,
          style: textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          formatAttemptTime(OverviewExample.timer, decimals: 1),
          style: textTheme.displayLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.small),
        const Text(AppStrings.attemptFinishHint, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.medium),
        const ExampleCube3D(maxWidth: 240),
        const SizedBox(height: AppSpacing.medium),
        ViewRotationControls(
          isTurned: false,
          onRotate: (_, _) {},
          onReset: noAction,
        ),
      ],
    );
  }
}

/// Il risultato: l'esito, i tempi e il pulsante per rivedere la solve.
class _AttemptResult extends StatelessWidget {
  const _AttemptResult();

  @override
  Widget build(BuildContext context) {
    final solve = OverviewExample.successSolve;
    final official = solve.official;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.outcomeLabel(solve.outcome),
          style: textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        if (official != null) ...[
          const SizedBox(height: AppSpacing.small),
          ReplicaTimeRow(
            label: AppStrings.attemptTimeOfficial,
            time: official,
            style: textTheme.titleLarge,
          ),
        ],
        const SizedBox(height: AppSpacing.medium),
        ReplicaTimeRow(label: AppStrings.attemptTimeMemo, time: solve.memo),
        ReplicaTimeRow(
          label: AppStrings.attemptTimeExecution,
          time: solve.execution,
        ),
        ReplicaTimeRow(label: AppStrings.attemptTimeTotal, time: solve.total),
        const SizedBox(height: AppSpacing.medium),
        const Text(AppStrings.attemptSaved, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.small),
        OutlinedButton(
          onPressed: noAction,
          child: const Text(AppStrings.attemptReview),
        ),
      ],
    );
  }
}

/// Una voce dello storico: l'esito con il tempo ufficiale, la data, i tempi
/// e, se ci sono, la causa e la nota, con l'icona della nota e il cestino.
/// Con [selected] la voce è accesa, come quando il tocco la apre.
class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry({required this.solve, this.selected = false});

  final ExampleSolve solve;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final official = solve.official;
    final cause = solve.cause;
    final note = solve.note;
    return Card(
      child: ListTile(
        selected: selected,
        title: Text(
          AppStrings.historyTitle(
            solve.outcome,
            official == null ? null : formatAttemptTime(official),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatSavedAt(solve.savedAt)),
            Text(
              AppStrings.historyTimes(
                formatAttemptTime(solve.memo),
                formatAttemptTime(solve.execution),
                formatAttemptTime(solve.total),
              ),
            ),
            if (cause != null) Text(AppStrings.historyCause(cause)),
            if (note.isNotEmpty)
              Text(note, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (note.isNotEmpty)
              const Icon(
                Icons.sticky_note_2_outlined,
                semanticLabel: AppStrings.historyHasNote,
              ),
            const IconButton(
              icon: Icon(Icons.delete_outline),
              tooltip: AppStrings.deleteAttempt,
              onPressed: noAction,
            ),
          ],
        ),
      ),
    );
  }
}

/// L'intestazione della revisione: l'esito, la data, i tempi e i due
/// pulsanti per copiare ed eliminare la solve. La solve è il DNF d'esempio.
class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader();

  @override
  Widget build(BuildContext context) {
    final solve = OverviewExample.dnfSolve;
    final official = solve.official;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.outcomeLabel(solve.outcome),
          style: textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          AppStrings.reviewSavedAt(formatSavedAt(solve.savedAt)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.small),
        if (official != null)
          ReplicaTimeRow(
            label: AppStrings.attemptTimeOfficial,
            time: official,
            style: textTheme.titleLarge,
          ),
        ReplicaTimeRow(label: AppStrings.attemptTimeMemo, time: solve.memo),
        ReplicaTimeRow(
          label: AppStrings.attemptTimeExecution,
          time: solve.execution,
        ),
        ReplicaTimeRow(label: AppStrings.attemptTimeTotal, time: solve.total),
        const SizedBox(height: AppSpacing.small),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.small,
          children: [
            OutlinedButton.icon(
              onPressed: noAction,
              icon: const Icon(Icons.copy_all),
              label: const Text(AppStrings.reviewCopyAll),
            ),
            OutlinedButton.icon(
              onPressed: noAction,
              icon: const Icon(Icons.delete_outline),
              label: const Text(AppStrings.deleteAttemptButton),
            ),
          ],
        ),
      ],
    );
  }
}

/// La riproduzione: il cubo in 3D, la posizione, la barra, i pulsanti, la
/// velocità, i comandi per girare la vista e, sotto, lo scramble.
class _ReviewReplay extends StatelessWidget {
  const _ReviewReplay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.reviewReplayTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.small),
        const ExampleCube3D(),
        Text(
          AppStrings.reviewPosition(
            OverviewExample.replayPosition,
            OverviewExample.replayLength,
          ),
          textAlign: TextAlign.center,
        ),
        Slider(
          value: OverviewExample.replayPosition.toDouble(),
          max: OverviewExample.replayLength.toDouble(),
          divisions: OverviewExample.replayLength,
          onChanged: (_) {},
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: Icon(Icons.skip_previous),
              tooltip: AppStrings.reviewRestart,
              onPressed: noAction,
            ),
            IconButton(
              icon: Icon(Icons.chevron_left),
              tooltip: AppStrings.reviewStepBack,
              onPressed: noAction,
            ),
            IconButton.filled(
              icon: Icon(Icons.play_arrow),
              tooltip: AppStrings.reviewPlay,
              onPressed: noAction,
            ),
            IconButton(
              icon: Icon(Icons.chevron_right),
              tooltip: AppStrings.reviewStepForward,
              onPressed: noAction,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          AppStrings.reviewSpeedTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.small),
        SegmentedButton<double>(
          showSelectedIcon: false,
          segments: [
            for (final speed in ReplayPlayer.speeds)
              ButtonSegment(
                value: speed,
                label: Text(AppStrings.reviewSpeed(speed)),
              ),
          ],
          selected: {1.0},
          onSelectionChanged: (_) {},
        ),
        const SizedBox(height: AppSpacing.small),
        ViewRotationControls(
          isTurned: false,
          onRotate: (_, _) {},
          onReset: noAction,
        ),
        const SizedBox(height: AppSpacing.large),
        const ReviewScrambleView(scramble: OverviewExample.scramble),
      ],
    );
  }
}

/// La scelta delle setup moves dell'analisi, quella tra le tre viste e, sotto,
/// la vista delle mosse a blocchi.
class _ReviewSections extends StatelessWidget {
  const _ReviewSections();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReviewSetupMovesSelector(
          selected: ReviewSetupMoves.attempt,
          onSelected: (_) {},
        ),
        const SizedBox(height: AppSpacing.large),
        ReviewSectionSelector(
          sections: ReviewSection.values,
          selected: ReviewSection.moves,
          onSelected: (_) {},
        ),
        const SizedBox(height: AppSpacing.medium),
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.reviewMovesTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            CopyButton(
              tooltip: AppStrings.reviewCopyMoves,
              textOf: () => OverviewExample.scramble,
            ),
          ],
        ),
        const Text(AppStrings.reviewMovesHint),
        const SizedBox(height: AppSpacing.small),
        _BlockCard(
          title: AppStrings.reviewBlockEdge(OverviewExample.edgeBlockLetter),
          timing: _timing(0, 9400),
          parts: const [
            (AppStrings.reviewPartSetup, OverviewExample.edgeBlockSetup),
            (
              AppStrings.reviewPartAlgorithm,
              OverviewExample.edgeBlockAlgorithm,
            ),
            (AppStrings.reviewPartUndo, OverviewExample.edgeBlockUndo),
          ],
        ),
        _BlockCard(
          title: AppStrings.reviewBlockCorner(
            OverviewExample.cornerBlockLetter,
          ),
          timing: _timing(9400, 11200),
          current: true,
          parts: const [
            (AppStrings.reviewPartSetup, OverviewExample.cornerBlockSetup),
            (
              AppStrings.reviewPartAlgorithm,
              OverviewExample.cornerBlockAlgorithm,
            ),
            (AppStrings.reviewPartUndo, OverviewExample.cornerBlockUndo),
          ],
        ),
      ],
    );
  }

  /// "Da 9.4, dura 11.2": l'inizio e la durata di un blocco, in millisecondi.
  static String _timing(int startMs, int durationMs) =>
      AppStrings.reviewBlockTiming(
        formatAttemptTime(Duration(milliseconds: startMs), decimals: 1),
        formatAttemptTime(Duration(milliseconds: durationMs), decimals: 1),
      );
}

/// Un blocco di mosse: il titolo con i tempi e le sue parti. Con [current] è
/// il blocco della riproduzione, con una mossa cerchiata nell'algoritmo.
class _BlockCard extends StatelessWidget {
  const _BlockCard({
    required this.title,
    required this.timing,
    required this.parts,
    this.current = false,
  });

  final String title;
  final String timing;
  final List<(String, List<String>)> parts;
  final bool current;

  /// La mossa cerchiata dell'algoritmo del blocco corrente.
  static const _currentMove = 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      color: current ? theme.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.small,
          vertical: 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.small,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      Text(timing, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                CopyButton(
                  tooltip: AppStrings.reviewCopySection,
                  textOf: () => title,
                ),
              ],
            ),
            for (final (label, moves) in parts)
              _MoveWrap(
                label: label,
                moves: moves,
                circled: current && label == AppStrings.reviewPartAlgorithm
                    ? _currentMove
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Le mosse di una parte di un blocco, una dopo l'altra, con l'etichetta della
/// parte. La mossa [circled], se c'è, ha il bordo.
class _MoveWrap extends StatelessWidget {
  const _MoveWrap({required this.label, required this.moves, this.circled});

  final String label;
  final List<String> moves;
  final int? circled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.small / 2),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          for (var i = 0; i < moves.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                border: i == circled
                    ? Border.all(color: theme.colorScheme.primary, width: 2)
                    : null,
                borderRadius: BorderRadius.circular(AppSpacing.small / 2),
              ),
              child: Text(moves[i], style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
    );
  }
}

/// La causa scelta e la nota, come nella vista dell'esito: la causa in un
/// elenco chiuso, il campo della nota e il pulsante per salvarla.
class _ReviewNote extends StatelessWidget {
  const _ReviewNote();

  @override
  Widget build(BuildContext context) {
    final solve = OverviewExample.dnfSolve;
    final cause = solve.cause;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.reviewNoteCauseLabel),
        DropdownButton<ErrorCause?>(
          isExpanded: true,
          value: cause,
          items: [
            if (cause != null)
              DropdownMenuItem<ErrorCause?>(
                value: cause,
                child: Text(AppStrings.reviewCause(cause)),
              ),
          ],
          onChanged: (_) {},
        ),
        const SizedBox(height: AppSpacing.large),
        Text(
          AppStrings.reviewNoteTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: AppStrings.reviewNoteLabel,
            border: OutlineInputBorder(),
          ),
          isEmpty: solve.note.isEmpty,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Text(solve.note),
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        FilledButton(
          onPressed: noAction,
          child: const Text(AppStrings.reviewNoteSave),
        ),
      ],
    );
  }
}
