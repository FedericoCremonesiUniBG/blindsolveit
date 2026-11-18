import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';

/// La scelta della causa che l'utente ritiene più adatta, tra nessuna e tutte
/// e sette. Sta sotto il titolo delle cause. Non mostra niente se la solve non
/// può avere una causa ([ReviewNoteState.canHaveCause]), cioè se è riuscita.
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
          DropdownButton<ErrorCause?>(
            key: const ValueKey('review-note-cause'),
            isExpanded: true,
            value: state.cause,
            items: [
              const DropdownMenuItem<ErrorCause?>(
                child: Text(AppStrings.reviewNoteNoCause),
              ),
              for (final cause in ErrorCause.values)
                DropdownMenuItem<ErrorCause?>(
                  value: cause,
                  child: Text(AppStrings.reviewCause(cause)),
                ),
            ],
            onChanged: state.chooseCause,
          ),
        ],
      ),
    );
  }
}

/// La nota dell'utente sulla solve: il campo di testo libero e il pulsante
/// "Salva la nota", che scrive nel deposito il testo e anche la causa scelta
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
