import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/app/transcription_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/interface_adapters/presenters/transcription_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/transcription_view_state.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

const _pickerKey = ValueKey('transcription-orientation');
const _startKey = ValueKey('transcription-start');
const _finishKey = ValueKey('transcription-finish');
const _countKey = ValueKey('transcription-count');
const _textKey = ValueKey('transcription-text');
const _copyKey = ValueKey('transcription-copy');
const _rewriteKey = ValueKey('transcription-rewrite');
const _resultKey = ValueKey('transcription-rewrite-result');
const _newKey = ValueKey('transcription-new');
const _useKey = ValueKey('transcription-use');

/// La schermata della trascrizione delle mosse: l'utente esegue mosse sul cubo
/// e l'app le scrive in notazione, perché si possano copiare.
///
/// Segue la fase della trascrizione (vedi [TranscriptionPhase]):
///
/// - **A riposo**: la scelta dell'orientamento con cui si tiene il cubo e il
///   pulsante per cominciare. Senza il cubo connesso il pulsante avvisa.
/// - **In corso**: il testo che cresce a ogni mossa e il pulsante per finire.
/// - **Finita**: il testo con il pulsante per copiarlo, la tastiera della
///   notazione per riscriverlo con le mosse wide, gli strati centrali o le
///   rotazioni, e il pulsante per una trascrizione nuova. La riscrittura si
///   accetta solo se sul cubo fa le stesse mosse; l'esito si legge sotto il
///   pulsante e sparisce appena si cambia il testo della tastiera.
///
/// **Una sola attività sulle mosse alla volta.** Come il tentativo, non ha
/// collegamenti ad altre sezioni né alla schermata di connessione: per
/// cominciare un'altra attività bisogna prima chiudere questa. Uscire toglie
/// la trascrizione in corso.
///
/// Con [offerUse] la schermata è aperta da un'altra per avere delle mosse (la
/// modifica delle setup moves, card #75), e a trascrizione finita è più
/// semplice: c'è un solo pulsante, quello per inserire le mosse, che chiude la
/// schermata dando il testo a chi l'ha aperta, e non ci sono né la tastiera né
/// la riscrittura. Chi ha aperto la schermata ha già la sua tastiera, con cui
/// scrivere le mosse wide, gli strati centrali e le rotazioni. Senza, il testo
/// si può copiare e riscrivere come sopra.
class TranscriptionScreen extends ConsumerWidget {
  const TranscriptionScreen({this.offerUse = false, super.key});

  /// Vero se la schermata offre di usare il testo trascritto e chiudersi.
  final bool offerUse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presenter = ref.watch(transcriptionPresenterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.sectionTranscription)),
      body: ScreenBody(
        child: _TranscriptionView(presenter: presenter, offerUse: offerUse),
      ),
    );
  }
}

/// Il corpo della schermata: sceglie cosa disegnare dalla fase e, alla
/// chiusura, lascia la trascrizione.
class _TranscriptionView extends StatefulWidget {
  const _TranscriptionView({required this.presenter, required this.offerUse});

  final TranscriptionPresenter presenter;
  final bool offerUse;

  @override
  State<_TranscriptionView> createState() => _TranscriptionViewState();
}

class _TranscriptionViewState extends State<_TranscriptionView> {
  @override
  void dispose() {
    widget.presenter.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final presenter = widget.presenter;
    return StreamBuilder<TranscriptionViewState>(
      stream: presenter.changes,
      initialData: presenter.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;
        return switch (state.phase) {
          TranscriptionPhase.idle => _IdleBody(
            state: state,
            presenter: presenter,
          ),
          TranscriptionPhase.recording => _RecordingBody(
            state: state,
            presenter: presenter,
          ),
          TranscriptionPhase.finished => _FinishedBody(
            state: state,
            presenter: presenter,
            offerUse: widget.offerUse,
          ),
        };
      },
    );
  }
}

/// Un avviso in evidenza, per un avvio rifiutato, una chiusura per
/// disconnessione o una riscrittura rifiutata. Come quello della schermata del
/// tentativo.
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

/// La scelta di come si tiene il cubo: un elenco delle 24 orientazioni, con lo
/// standard in cima. Come quello della schermata del tentativo, ma la scelta
/// vale solo per la trascrizione.
class _OrientationPicker extends StatelessWidget {
  const _OrientationPicker({required this.selected, required this.onChanged});

  final Orientation selected;
  final ValueChanged<Orientation> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(AppStrings.transcriptionOrientationLabel),
        DropdownButton<Orientation>(
          key: _pickerKey,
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

/// La trascrizione scritta finora, in una scheda. Con [text] vuoto mostra
/// [emptyText] al suo posto. Con [copyable] c'è anche l'icona per copiare il
/// testo negli appunti, se il testo non è vuoto.
///
/// Il testo sta in un `Expanded`, così con una trascrizione lunga o con
/// caratteri grandi va a capo invece di uscire dallo spazio.
class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({
    required this.text,
    required this.emptyText,
    this.copyable = false,
  });

  final String text;
  final String emptyText;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Row(
          children: [
            Expanded(
              child: text.isEmpty
                  ? Text(emptyText)
                  : Text(text, key: _textKey, style: style),
            ),
            if (copyable && text.isNotEmpty)
              CopyButton(
                key: _copyKey,
                textOf: () => text,
                tooltip: AppStrings.transcriptionCopy,
              ),
          ],
        ),
      ),
    );
  }
}

/// A riposo: l'eventuale avviso, la scelta dell'orientamento e il pulsante per
/// cominciare.
class _IdleBody extends StatelessWidget {
  const _IdleBody({required this.state, required this.presenter});

  final TranscriptionViewState state;
  final TranscriptionPresenter presenter;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.cubeNotConnected) ...[
            const _Notice(AppStrings.transcriptionCubeNotConnected),
            const SizedBox(height: AppSpacing.small),
          ],
          const Text(AppStrings.transcriptionIdleHint),
          const SizedBox(height: AppSpacing.medium),
          _OrientationPicker(
            selected: state.orientation,
            onChanged: presenter.chooseOrientation,
          ),
          const SizedBox(height: AppSpacing.medium),
          FilledButton(
            key: _startKey,
            onPressed: presenter.start,
            child: const Text(AppStrings.transcriptionStart),
          ),
        ],
      ),
    );
  }
}

/// In corso: il testo che cresce a ogni mossa, con il conto delle mosse, e il
/// pulsante per finire.
class _RecordingBody extends StatelessWidget {
  const _RecordingBody({required this.state, required this.presenter});

  final TranscriptionViewState state;
  final TranscriptionPresenter presenter;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.transcriptionRecording,
            style: textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            AppStrings.transcriptionMoveCount(state.moveCount),
            key: _countKey,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.small),
          _TranscriptCard(
            text: state.text,
            emptyText: AppStrings.transcriptionWaiting,
          ),
          const SizedBox(height: AppSpacing.medium),
          FilledButton(
            key: _finishKey,
            onPressed: presenter.finish,
            child: const Text(AppStrings.transcriptionFinish),
          ),
        ],
      ),
    );
  }
}

/// Finita: il testo da copiare, la tastiera per riscriverlo e il pulsante per
/// una trascrizione nuova. Con `offerUse` niente tastiera né riscrittura: il
/// pulsante per inserire le mosse nella schermata che ha aperto questa.
///
/// Tiene lo stato della tastiera ([NotationInputState]), che parte dal testo
/// della trascrizione, e l'esito dell'ultima riscrittura. Il testo della
/// tastiera è dell'utente: una riscrittura accettata non lo cambia, perché è
/// già quello che l'utente ha scritto.
class _FinishedBody extends StatefulWidget {
  const _FinishedBody({
    required this.state,
    required this.presenter,
    required this.offerUse,
  });

  final TranscriptionViewState state;
  final TranscriptionPresenter presenter;
  final bool offerUse;

  @override
  State<_FinishedBody> createState() => _FinishedBodyState();
}

class _FinishedBodyState extends State<_FinishedBody> {
  late final NotationInputState _notation;

  /// L'esito dell'ultima riscrittura chiesta, finché il testo della tastiera
  /// non cambia; `null` se non ce n'è.
  RewriteResult? _result;

  @override
  void initState() {
    super.initState();
    _notation = NotationInputState(widget.state.text)
      ..addListener(_onNotationChanged);
  }

  @override
  void dispose() {
    _notation.dispose();
    super.dispose();
  }

  /// Un esito riguarda il testo che era scritto: appena il testo cambia non
  /// vale più.
  void _onNotationChanged() {
    if (_result != null) {
      setState(() => _result = null);
    }
  }

  void _apply() {
    final result = widget.presenter.rewrite(_notation.text);
    setState(() => _result = result);
  }

  /// Chiude la schermata dando il testo della trascrizione.
  void _use() {
    Navigator.of(context).pop(widget.state.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final textTheme = Theme.of(context).textTheme;
    final result = _result;
    final message = result == null
        ? null
        : AppStrings.transcriptionRewriteResult(result);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.stoppedByDisconnection) ...[
            const _Notice(AppStrings.transcriptionStopped),
            const SizedBox(height: AppSpacing.small),
          ],
          Text(
            AppStrings.transcriptionFinished,
            style: textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            AppStrings.transcriptionMoveCount(state.moveCount),
            key: _countKey,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.small),
          _TranscriptCard(
            text: state.text,
            emptyText: AppStrings.transcriptionEmpty,
            copyable: true,
          ),
          if (widget.offerUse) ...[
            if (state.text.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.medium),
              const Text(AppStrings.transcriptionUseHint),
              const SizedBox(height: AppSpacing.small),
              FilledButton(
                key: _useKey,
                onPressed: _use,
                child: const Text(AppStrings.transcriptionUse),
              ),
            ],
          ] else ...[
            const SizedBox(height: AppSpacing.medium),
            const Text(AppStrings.transcriptionRewriteHint),
            const SizedBox(height: AppSpacing.small),
            NotationInput(
              state: _notation,
              label: AppStrings.transcriptionKeyboardLabel,
            ),
            const SizedBox(height: AppSpacing.medium),
            FilledButton(
              key: _rewriteKey,
              onPressed: _apply,
              child: const Text(AppStrings.transcriptionRewrite),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.small),
              if (result == RewriteResult.accepted)
                Text(message, key: _resultKey, textAlign: TextAlign.center)
              else
                _Notice(message, key: _resultKey),
            ],
          ],
          const SizedBox(height: AppSpacing.medium),
          OutlinedButton(
            key: _newKey,
            onPressed: widget.presenter.reset,
            child: const Text(AppStrings.transcriptionNew),
          ),
        ],
      ),
    );
  }
}
