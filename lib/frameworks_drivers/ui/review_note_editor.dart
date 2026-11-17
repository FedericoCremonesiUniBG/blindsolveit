import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

/// L'esito dell'ultimo salvataggio della nota, per la riga sotto il pulsante.
enum _Status { none, saved, failed }

/// La nota dell'utente sulla solve: un testo libero e la causa che ritiene più
/// adatta, scelta tra tutte e sette (non solo tra quelle che l'app suggerisce).
///
/// Parte dalla nota già salvata, [note] e [cause]. Il pulsante "Salva la
/// nota" si accende solo quando qualcosa è cambiato rispetto all'ultimo
/// salvataggio e scrive nel deposito con `saveNoteProvider`. Un testo vuoto
/// senza causa toglie la nota. Se il salvataggio fallisce lo dice e lascia
/// quello che l'utente ha scritto, per riprovare.
///
/// Le modifiche non salvate si perdono quando la schermata si chiude.
class ReviewNoteEditor extends ConsumerStatefulWidget {
  const ReviewNoteEditor({
    required this.attemptId,
    required this.note,
    required this.cause,
    super.key,
  });

  /// L'id della solve a cui appartiene la nota.
  final int attemptId;

  /// La nota salvata, vuota se non ce n'è.
  final String note;

  /// La causa scelta e salvata, o `null`.
  final ErrorCause? cause;

  @override
  ConsumerState<ReviewNoteEditor> createState() => _ReviewNoteEditorState();
}

class _ReviewNoteEditorState extends ConsumerState<ReviewNoteEditor> {
  late final TextEditingController _controller;
  late String _savedNote;
  late ErrorCause? _savedCause;
  late ErrorCause? _cause;
  bool _saving = false;
  _Status _status = _Status.none;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.note);
    _savedNote = widget.note;
    _savedCause = widget.cause;
    _cause = widget.cause;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Vero se il testo o la causa sono diversi da quelli salvati.
  bool get _changed => _controller.text != _savedNote || _cause != _savedCause;

  Future<void> _save() async {
    final note = _controller.text;
    final cause = _cause;
    final saveNote = ref.read(saveNoteProvider);
    setState(() {
      _saving = true;
      _status = _Status.none;
    });
    var written = false;
    try {
      written = await saveNote(widget.attemptId, note: note, cause: cause);
    } on Object {
      written = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      if (written) {
        _savedNote = note;
        _savedCause = cause;
      }
      _status = written ? _Status.saved : _Status.failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.reviewNoteTitle, style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.small),
        TextField(
          key: const ValueKey('review-note-field'),
          controller: _controller,
          minLines: 2,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: AppStrings.reviewNoteLabel,
            hintText: AppStrings.reviewNoteHint,
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => _status = _Status.none),
        ),
        const SizedBox(height: AppSpacing.medium),
        const Text(AppStrings.reviewNoteCauseLabel),
        DropdownButton<ErrorCause?>(
          key: const ValueKey('review-note-cause'),
          isExpanded: true,
          value: _cause,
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
          onChanged: (cause) => setState(() {
            _cause = cause;
            _status = _Status.none;
          }),
        ),
        const SizedBox(height: AppSpacing.small),
        FilledButton(
          key: const ValueKey('review-note-save'),
          onPressed: _changed && !_saving ? _save : null,
          child: const Text(AppStrings.reviewNoteSave),
        ),
        if (_status != _Status.none) ...[
          const SizedBox(height: AppSpacing.small),
          _StatusLine(failed: _status == _Status.failed),
        ],
      ],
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
