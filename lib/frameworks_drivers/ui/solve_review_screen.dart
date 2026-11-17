import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_analysis_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_moves_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_note_editor.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_replay_panel.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_message.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// La schermata di revisione di una solve salvata: l'esito con i tempi, la
/// riproduzione mossa per mossa sulla vista 3D, le mosse divise per blocco, le
/// lettere eseguite e quelle attese e le cause possibili degli errori.
///
/// Legge la solve dal deposito ([savedAttemptProvider]) e ne costruisce la
/// revisione una volta sola con il `SolveReviewPresenter`. Il cubo della
/// riproduzione è una scena privata della schermata, che non tocca la vista del
/// cubo connesso, e la riproduzione si ferma quando la schermata si chiude.
///
/// In fondo c'è la nota dell'utente ([ReviewNoteEditor]): è l'unica cosa che la
/// schermata scrive nel deposito.
///
/// Non ha collegamenti ad altre sezioni: si apre sopra quella da cui viene
/// (lo storico o il risultato di un tentativo) e per tornare bisogna chiuderla.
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
  late final SolveReviewState _review;
  late final Cube3DRenderer _renderer;
  late final Cube3DPresenter _presenter;
  late final ReplayPlayer _player;

  @override
  void initState() {
    super.initState();
    _review = ref.read(solveReviewPresenterProvider).review(widget.saved);
    _renderer = Cube3DRenderer();
    _presenter = Cube3DPresenter(_renderer);
    _player = ReplayPlayer(SolveReplay(_presenter, widget.saved.attempt));
  }

  @override
  void dispose() {
    _player.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final review = _review;
    final letters = review.letters;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      children: [
        _Header(review: review),
        const SizedBox(height: AppSpacing.large),
        ReviewReplayPanel(
          renderer: _renderer,
          presenter: _presenter,
          player: _player,
        ),
        if (review.moves.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.large),
          ReviewMovesView(review: review, player: _player),
        ],
        if (letters != null) ...[
          const SizedBox(height: AppSpacing.large),
          ReviewLettersView(letters: letters, onShow: _player.goTo),
        ],
        const SizedBox(height: AppSpacing.large),
        ReviewDiagnosisView(review: review, onShow: _player.goTo),
        const SizedBox(height: AppSpacing.large),
        ReviewNoteEditor(
          attemptId: widget.saved.id,
          note: review.note,
          cause: review.userCause,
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
