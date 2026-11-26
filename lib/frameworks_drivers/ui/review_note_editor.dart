import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';

/// Le sette cause d'errore, ognuna da scegliere o togliere con un tocco, tutte
/// in vista insieme: le [chosen] sono accese. Chiama [onChanged] con la causa
/// toccata e se adesso è scelta. Nessuna spunta sul pulsante, che resterebbe
/// più largo.
class ReviewCauseChips extends StatelessWidget {
  const ReviewCauseChips({
    required this.chosen,
    required this.onChanged,
    super.key,
  });

  /// Le cause scelte.
  final Set<ErrorCause> chosen;

  /// Chiamata quando si tocca una causa, con la causa e se adesso è scelta.
  final void Function(ErrorCause cause, bool isChosen) onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      key: const ValueKey('review-note-cause'),
      spacing: AppSpacing.small,
      runSpacing: AppSpacing.small / 2,
      children: [
        for (final cause in ErrorCause.values)
          FilterChip(
            key: ValueKey('review-note-cause-${cause.name}'),
            label: Text(AppStrings.reviewCause(cause)),
            selected: chosen.contains(cause),
            showCheckmark: false,
            onSelected: (isChosen) => onChanged(cause, isChosen),
          ),
      ],
    );
  }
}

/// La scelta delle cause che l'utente ritiene più adatte, nessuna, una o più
/// tra tutte e sette. Valgono per la solve intera. Sta sotto il titolo delle
/// cause. Non mostra niente se la solve non può avere cause
/// ([ReviewNoteState.canHaveCause]), cioè se è riuscita.
///
/// Scegliere una causa non scrive nel deposito: lo fa il pulsante di
/// [ReviewNoteEditor].
class ReviewCauseField extends StatelessWidget {
  const ReviewCauseField({required this.state, super.key});

  final ReviewNoteState state;

  @override
  Widget build(BuildContext context) {
    if (!state.canHaveCause) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: state,
      builder: (context, child) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(AppStrings.reviewNoteCauseLabel),
          Text(
            AppStrings.reviewNoteCausesHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.small),
          ReviewCauseChips(
            chosen: state.causes,
            onChanged: (cause, isChosen) =>
                state.setCause(cause, chosen: isChosen),
          ),
        ],
      ),
    );
  }
}

/// La nota dell'utente sulla solve: il campo di testo libero e il pulsante
/// "Salva la nota", che scrive nel deposito il testo e anche le cause scelte
/// con [ReviewCauseField]. Il pulsante si accende solo quando qualcosa è
/// cambiato rispetto all'ultimo salvataggio.
///
/// Le modifiche non salvate si perdono quando la schermata si chiude, non
/// quando si cambia sezione.
class ReviewNoteEditor extends StatelessWidget {
  const ReviewNoteEditor({required this.state, super.key});

  final ReviewNoteState state;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: state,
      builder: (context, child) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AppStrings.reviewNoteTitle, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.small),
          TextField(
            key: const ValueKey('review-note-field'),
            controller: state.text,
            minLines: 2,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              labelText: AppStrings.reviewNoteLabel,
              hintText: AppStrings.reviewNoteHint,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => state.textChanged(),
          ),
          const SizedBox(height: AppSpacing.small),
          FilledButton(
            key: const ValueKey('review-note-save'),
            onPressed: state.canSave ? state.save : null,
            child: const Text(AppStrings.reviewNoteSave),
          ),
          if (state.status != NoteSaveStatus.none) ...[
            const SizedBox(height: AppSpacing.small),
            _StatusLine(failed: state.status == NoteSaveStatus.failed),
          ],
        ],
      ),
    );
  }
}

/// La riga che dice se la nota è stata salvata o no.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.failed});

  final bool failed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Text(
      failed ? AppStrings.reviewNoteNotSaved : AppStrings.reviewNoteSaved,
      key: const ValueKey('review-note-status'),
      textAlign: TextAlign.center,
      style: failed ? TextStyle(color: colors.error) : null,
    );
  }
}
