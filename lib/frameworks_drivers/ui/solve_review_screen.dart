import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/delete_attempt_flow.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_analysis_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_moves_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_editor.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_replay_panel.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_scramble_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_setup_moves_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_message.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// La schermata di revisione di una solve salvata: l'esito con i tempi, la
/// riproduzione mossa per mossa sulla vista 3D, lo scramble e, a scelta, una
/// di tre sezioni: le mosse divise per blocco, le lettere eseguite e quelle
/// attese con la parità, l'esito spiegato con le cause possibili degli errori
/// e la nota dell'utente.
///
/// Legge la solve dal deposito ([savedAttemptProvider]) e ne costruisce la
/// revisione con il `SolveReviewPresenter`, all'apertura e di nuovo quando
/// l'utente sceglie altre setup moves per l'analisi. Il cubo della riproduzione
/// è una scena privata della schermata, che non tocca la vista del cubo
/// connesso, e la riproduzione si ferma quando la schermata si chiude.
///
/// Sopra la scelta delle sezioni ([ReviewSetupMovesSelector]) si decide quali
/// setup moves e algoritmi usa l'analisi: quelli salvati nel tentativo, come
/// all'apertura, o quelli in uso adesso (card #83), utili per rivedere una
/// solve fatta prima di cambiarli. Cambia solo la vista: né la solve salvata né
/// la riproduzione né la nota.
///
/// Sotto l'esito ci sono due pulsanti: uno copia negli appunti la solve intera
/// (per condividerla) e uno la elimina dal deposito, dopo una conferma, e
/// chiude la schermata. Sotto lo scramble i pulsanti di [ReviewSectionSelector]
/// scelgono quale sezione vedere; si parte dalla prima. Nella sezione
/// dell'esito, subito sotto il titolo, ci sono le cause che l'utente ritiene
/// più adatte, anche più di una ([ReviewCauseField], non per una solve
/// riuscita), e in fondo la sua nota ([ReviewNoteEditor]). Nota e eliminazione
/// sono le sole cose che la schermata scrive nel deposito.
///
/// Non ha collegamenti ad altre sezioni dell'app: si apre sopra quella da cui
/// viene (lo storico o il risultato di un tentativo) e per tornare bisogna
/// chiuderla.
class SolveReviewScreen extends ConsumerWidget {
  const SolveReviewScreen({required this.attemptId, super.key});

  /// L'id con cui il deposito ritrova la solve.
  final int attemptId;

  /// Apre la revisione della solve [attemptId] sopra la schermata corrente.
  static Future<void> open(BuildContext context, int attemptId) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SolveReviewScreen(attemptId: attemptId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(savedAttemptProvider(attemptId));
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.reviewTitle)),
      body: ScreenBody(
        child: loading.when(
          data: (saved) => saved == null
              ? const ScreenMessage(AppStrings.reviewNotFound)
              : _ReviewView(saved: saved),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              const ScreenMessage(AppStrings.reviewUnavailable),
        ),
      ),
    );
  }
}

/// Il corpo della schermata, pronta la solve: tiene la revisione, la scena 3D
/// e il lettore della riproduzione, e li chiude con la schermata.
class _ReviewView extends ConsumerStatefulWidget {
  const _ReviewView({required this.saved});

  final SavedAttempt saved;

  @override
  ConsumerState<_ReviewView> createState() => _ReviewViewState();
}

class _ReviewViewState extends ConsumerState<_ReviewView> {
  late SolveReviewState _review;
  late final Cube3DRenderer _renderer;
  late final Cube3DPresenter _presenter;
  late final ReplayPlayer _player;
  late final ReviewNoteState _note;
  late final List<ReviewSection> _sections;
  late ReviewSection _section;

  @override
  void initState() {
    super.initState();
    _review = ref.read(solveReviewPresenterProvider).review(widget.saved);
    _renderer = Cube3DRenderer();
    _presenter = Cube3DPresenter(_renderer);
    _player = ReplayPlayer(SolveReplay(_presenter, widget.saved.attempt));
    _note = ReviewNoteState(
      attemptId: widget.saved.id,
      note: _review.note,
      causes: _review.userCauses,
      canHaveCause: _review.result.outcome != Outcome.success,
      saveNote: (id, {required note, required causes}) =>
          ref.read(saveNoteProvider)(id, note: note, causes: causes),
    );
    // Le sezioni che la solve ha: senza mosse (una solve mai cominciata) o
    // senza lettere (nessuna analisi) quella sezione manca.
    _sections = [
      if (_review.moves.isNotEmpty) ReviewSection.moves,
      if (_review.letters != null) ReviewSection.letters,
      ReviewSection.outcome,
    ];
    _section = _sections.first;
  }

  @override
  void dispose() {
    _note.dispose();
    _player.dispose();
    _renderer.dispose();
    super.dispose();
  }

  /// Rianalizza la solve con le setup moves scelte: quelle del tentativo o
  /// quelle in uso adesso, lette in questo momento. La riproduzione, la nota e
  /// la sezione scelta restano come sono.
  void _chooseSetupMoves(ReviewSetupMoves source) {
    if (source == _review.setupMoves) {
      return;
    }
    final current = source == ReviewSetupMoves.current
        ? ref.read(setupMovesPreferenceProvider).current
        : null;
    setState(() {
      _review = ref
          .read(solveReviewPresenterProvider)
          .review(widget.saved, currentSetupMoves: current);
    });
  }

  /// Elimina la solve, se l'utente conferma, e chiude la schermata.
  Future<void> _delete() async {
    final deleted = await deleteAttemptAfterConfirm(
      context,
      ref,
      widget.saved.id,
    );
    if (deleted && mounted) {
      Navigator.of(context).pop();
    }
  }

  /// La sezione scelta, con la sua vista.
  Widget _sectionView() {
    final review = _review;
    final letters = review.letters;
    return switch (_section) {
      ReviewSection.moves => ReviewMovesView(review: review, player: _player),
      ReviewSection.letters =>
        letters == null
            ? const SizedBox.shrink()
            : ReviewLettersView(letters: letters, onShow: _player.goTo),
      ReviewSection.outcome => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReviewDiagnosisView(
            review: review,
            onShow: _player.goTo,
            header: _note.canHaveCause ? ReviewCauseField(state: _note) : null,
          ),
          const SizedBox(height: AppSpacing.large),
          ReviewNoteEditor(state: _note),
        ],
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final review = _review;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      children: [
        _Header(review: review),
        const SizedBox(height: AppSpacing.small),
        _Actions(
          onCopyAll: () => copyToClipboard(context, reviewSolveText(review)),
          onDelete: _delete,
        ),
        const SizedBox(height: AppSpacing.large),
        ReviewReplayPanel(
          renderer: _renderer,
          presenter: _presenter,
          player: _player,
        ),
        if (review.scramble.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.large),
          ReviewScrambleView(scramble: review.scramble),
        ],
        if (review.hasAnalysis) ...[
          const SizedBox(height: AppSpacing.large),
          ReviewSetupMovesSelector(
            selected: review.setupMoves,
            onSelected: _chooseSetupMoves,
          ),
        ],
        if (_sections.length > 1) ...[
          const SizedBox(height: AppSpacing.large),
          ReviewSectionSelector(
            sections: _sections,
            selected: _section,
            onSelected: (section) => setState(() => _section = section),
          ),
        ],
        const SizedBox(height: AppSpacing.medium),
        _sectionView(),
      ],
    );
  }
}

/// I due pulsanti sotto l'esito: copiare la solve intera negli appunti ed
/// eliminarla.
class _Actions extends StatelessWidget {
  const _Actions({required this.onCopyAll, required this.onDelete});

  final VoidCallback onCopyAll;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.small,
      children: [
        OutlinedButton.icon(
          key: const ValueKey('review-copy-all'),
          onPressed: onCopyAll,
          icon: const Icon(Icons.copy_all),
          label: const Text(AppStrings.reviewCopyAll),
        ),
        OutlinedButton.icon(
          key: const ValueKey('review-delete'),
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline),
          label: const Text(AppStrings.deleteAttemptButton),
        ),
      ],
    );
  }
}

/// L'esito, la data e i tempi della solve.
class _Header extends StatelessWidget {
  const _Header({required this.review});

  final SolveReviewState review;

  @override
  Widget build(BuildContext context) {
    final result = review.result;
    final official = result.officialTime;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.outcomeLabel(result.outcome),
          key: const ValueKey('review-outcome'),
          style: textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          AppStrings.reviewSavedAt(formatSavedAt(review.savedAt)),
          key: const ValueKey('review-saved-at'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.small),
        if (official != null)
          _TimeRow(
            label: AppStrings.attemptTimeOfficial,
            time: official,
            style: textTheme.titleLarge,
          ),
        _TimeRow(label: AppStrings.attemptTimeMemo, time: result.memoTime),
        _TimeRow(
          label: AppStrings.attemptTimeExecution,
          time: result.executionTime,
        ),
        _TimeRow(label: AppStrings.attemptTimeTotal, time: result.totalTime),
      ],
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
