import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/delete_attempt_flow.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_message.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';

/// Lo storico delle solve salvate: un elenco dalla più recente alla più
/// vecchia, con la data, l'esito, i tempi e la nota di ognuna. Il tocco su una
/// voce apre la revisione di quella solve, l'icona del cestino la elimina dopo
/// una conferma.
///
/// Legge solo i riepiloghi ([attemptSummariesProvider]), senza le mosse. Non ha
/// collegamenti ad altre sezioni: si apre dalla schermata iniziale e per
/// tornare bisogna chiuderla. La revisione si apre sopra lo storico, e quando
/// si chiude l'elenco mostra la nota appena scritta.
class SolveHistoryScreen extends ConsumerWidget {
  const SolveHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(attemptSummariesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionReview)),
      body: ScreenBody(
        child: loading.when(
          // Mentre l'elenco si rilegge dopo una nota resta quello di prima,
          // senza far comparire l'attesa.
          skipLoadingOnReload: true,
          data: (summaries) => summaries.isEmpty
              ? const ScreenMessage(AppStrings.historyEmpty)
              : _HistoryList(summaries: summaries),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              const ScreenMessage(AppStrings.historyUnavailable),
        ),
      ),
    );
  }
}

/// L'elenco delle voci, nell'ordine in cui arrivano.
class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.summaries});

  final List<AttemptSummary> summaries;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.medium),
      itemCount: summaries.length,
      itemBuilder: (context, index) => _HistoryEntry(summary: summaries[index]),
    );
  }
}

/// Una solve dell'elenco: l'esito con il tempo ufficiale, la data, i tempi di
/// memo, esecuzione e totale e, se ci sono, la causa scelta e la nota.
class _HistoryEntry extends ConsumerWidget {
  const _HistoryEntry({required this.summary});

  final AttemptSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = summary.result;
    final official = result.officialTime;
    final causes = summary.userCauses;
    final note = summary.note;
    return Card(
      child: ListTile(
        key: ValueKey('history-item-${summary.id}'),
        title: Text(
          AppStrings.historyTitle(
            result.outcome,
            official == null ? null : formatAttemptTime(official),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatSavedAt(summary.savedAt)),
            Text(
              AppStrings.historyTimes(
                formatAttemptTime(result.memoTime),
                formatAttemptTime(result.executionTime),
                formatAttemptTime(result.totalTime),
              ),
            ),
            if (causes.isNotEmpty) Text(AppStrings.historyCauses(causes)),
            if (note.isNotEmpty)
              Text(note, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (summary.hasNote)
              Icon(
                Icons.sticky_note_2_outlined,
                key: ValueKey('history-note-${summary.id}'),
                semanticLabel: AppStrings.historyHasNote,
              ),
            IconButton(
              key: ValueKey('history-delete-${summary.id}'),
              icon: const Icon(Icons.delete_outline),
              tooltip: AppStrings.deleteAttempt,
              onPressed: () =>
                  deleteAttemptAfterConfirm(context, ref, summary.id),
            ),
          ],
        ),
        onTap: () => SolveReviewScreen.open(context, summary.id),
      ),
    );
  }
}
