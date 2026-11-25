import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_touch_rotation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/tutorial_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';
import 'package:blindsolveit/interface_adapters/presenters/tutorial_replay.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

const _stepKey = ValueKey('tutorial-step');
const _titleKey = ValueKey('tutorial-title');
const _textKey = ValueKey('tutorial-text');
const _previousKey = ValueKey('tutorial-previous');
const _nextKey = ValueKey('tutorial-next');
const _positionKey = ValueKey('tutorial-position');
const _sliderKey = ValueKey('tutorial-slider');
const _restartKey = ValueKey('tutorial-restart');
const _backKey = ValueKey('tutorial-back');
const _playKey = ValueKey('tutorial-play');
const _forwardKey = ValueKey('tutorial-forward');
const _speedKey = ValueKey('tutorial-speed');

/// La chiave del titolo del passo, per ritrovarlo nei test.
const tutorialTitleKey = _titleKey;

/// La chiave del testo che spiega il passo.
const tutorialTextKey = _textKey;

/// La chiave del numero del passo (`Passo 3 di 10`).
const tutorialStepKey = _stepKey;

/// La chiave del pulsante del passo precedente.
const tutorialPreviousKey = _previousKey;

/// La chiave del pulsante del passo successivo.
const tutorialNextKey = _nextKey;

/// La chiave del testo con la posizione nel passo (`Mossa 2 di 16`).
const tutorialPositionKey = _positionKey;

/// La chiave della barra per scorrere le mosse del passo.
const tutorialSliderKey = _sliderKey;

/// La chiave del pulsante per tornare all'inizio del passo.
const tutorialRestartKey = _restartKey;

/// La chiave del pulsante della mossa precedente.
const tutorialBackKey = _backKey;

/// La chiave del pulsante per far partire e fermare la riproduzione.
const tutorialPlayKey = _playKey;

/// La chiave del pulsante della mossa successiva.
const tutorialForwardKey = _forwardKey;

/// La chiave della scelta della velocità.
const tutorialSpeedKey = _speedKey;

/// Il tutorial del metodo Old Pochmann: un passo alla volta, con il cubo in
/// 3D che anima le mosse e gli sticker in evidenza, e lo sviluppo piatto che
/// mostra anche quelli nascosti dal 3D.
///
/// Ogni passo ha un titolo, il testo che lo spiega, il cubo con i pulsanti per
/// girarlo (x, y, z, come nella vista del cubo), i comandi per riprodurre le
/// sue mosse (posizione, barra, pulsanti e velocità), le mosse divise in parti
/// e lo sviluppo piatto. Si passa da un passo all'altro con due pulsanti, che
/// stanno subito sotto il numero del passo e prima del titolo: il titolo può
/// andare a capo, e così i pulsanti restano sempre nello stesso punto,
/// qualunque sia il passo. Ogni passo riparte dall'inizio, e la riproduzione
/// si fa partire a mano. Gli esempi sono sempre quelli di base del metodo
/// (lettere Speffz, bianco in alto e verde davanti), non le impostazioni
/// dell'utente.
///
/// Gli sticker in evidenza e le lettere dello sviluppo piatto seguono i pezzi
/// quando si spostano. Girare la vista cambia solo il cubo in 3D: lo sviluppo
/// piatto resta com'è, e gli sticker in evidenza si vedono dove la vista li
/// porta.
///
/// La scena 3D è una sola e privata del tutorial: non usa il cubo connesso e
/// non legge né scrive niente. Come le altre schermate delle sezioni non ha
/// barra in basso né collegamenti ad altre sezioni o alla schermata di
/// connessione.
///
/// [steps] sono i passi da mostrare; senza, quelli di `ContentService`.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({this.steps, super.key});

  /// La larghezza massima del cubo: più piccolo di quello della vista dal
  /// vivo, perché in basso ci sono ancora i comandi e lo sviluppo piatto.
  static const cubeMaxWidth = 320.0;

  /// I passi da mostrare, o `null` per quelli del `ContentService`.
  final List<TutorialStep>? steps;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  late final Cube3DRenderer _renderer;
  late final Cube3DPresenter _presenter;
  late final TutorialPlayer _player;

  @override
  void initState() {
    super.initState();
    _renderer = Cube3DRenderer();
    _presenter = Cube3DPresenter(_renderer);
    final steps = widget.steps ?? ContentService().tutorialSteps;
    _player = TutorialPlayer(TutorialReplay(_presenter, steps));
  }

  @override
  void dispose() {
    _player.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.tutorialTitle)),
      body: ScreenBody(
        child: ListenableBuilder(
          listenable: _player,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(AppSpacing.medium),
            children: _children(context),
          ),
        ),
      ),
    );
  }

  List<Widget> _children(BuildContext context) {
    final replay = _player.replay;
    final step = replay.step;
    final cells = replay.highlightedCells;
    final theme = Theme.of(context);
    return [
      Text(
        AppStrings.tutorialStepOf(replay.stepIndex + 1, replay.stepCount),
        key: _stepKey,
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: AppSpacing.small),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: _previousKey,
              onPressed: replay.isFirstStep ? null : _player.previousStep,
              child: const Text(AppStrings.tutorialPrevious),
            ),
          ),
          const SizedBox(width: AppSpacing.small),
          Expanded(
            child: FilledButton(
              key: _nextKey,
              onPressed: replay.isLastStep ? null : _player.nextStep,
              child: const Text(AppStrings.tutorialNext),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.medium),
      Text(
        AppStrings.tutorialStepTitle(step),
        key: _titleKey,
        style: theme.textTheme.titleLarge,
      ),
      const SizedBox(height: AppSpacing.small),
      Text(AppStrings.tutorialText(step), key: _textKey),
      const SizedBox(height: AppSpacing.medium),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: TutorialScreen.cubeMaxWidth,
          ),
          // Si ricostruisce a ogni cambio della scena: con la vista girata o
          // una mossa in corso le caselle in evidenza cambiano.
          child: CubeTouchRotation(
            onRotate: _presenter.rotateView,
            child: ListenableBuilder(
              listenable: _renderer,
              builder: (context, _) => Cube3DRendererView(
                renderer: _renderer,
                highlight: _cubeHighlight(replay),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.small),
      // La scena avvisa a ogni rotazione della vista: basta ascoltarla per
      // sapere se il ripristino serve.
      ListenableBuilder(
        listenable: _renderer,
        builder: (context, _) => ViewRotationControls(
          isTurned: _presenter.isViewTurned,
          onRotate: _presenter.rotateView,
          onReset: _presenter.resetView,
        ),
      ),
      const SizedBox(height: AppSpacing.small),
      if (replay.length == 0)
        const Text(AppStrings.tutorialNoMoves, textAlign: TextAlign.center)
      else
        _Controls(player: _player),
      if (step.parts.isNotEmpty) ..._parts(theme, step),
      const SizedBox(height: AppSpacing.large),
      Text(AppStrings.tutorialFlatNetTitle, style: theme.textTheme.titleMedium),
      const Text(AppStrings.tutorialFlatNetHint),
      const SizedBox(height: AppSpacing.small),
      Center(
        child: FlatNetView(
          net: FlatNet.fromState(replay.state),
          highlight: cells,
          letters: replay.letters,
        ),
      ),
      const SizedBox(height: AppSpacing.large),
      Text(AppStrings.tutorialDefaultsNote, style: theme.textTheme.bodySmall),
    ];
  }

  /// Le caselle da evidenziare nella vista 3D, nel suo riferimento: gli sticker
  /// seguiti dal replay, che sono nel riferimento del cubo, portati dove la
  /// vista girata li mostra. Mentre una mossa gira sono ancora dove stavano
  /// prima della mossa.
  Set<StickerCell> _cubeHighlight(TutorialReplay replay) {
    final cells = _renderer.isAnimating
        ? replay.highlightedCellsBeforeMove
        : replay.highlightedCells;
    final view = _renderer.orientation;
    return {for (final cell in cells) cell.inView(view)};
  }

  /// Le mosse del passo, una riga per parte con il suo nome.
  List<Widget> _parts(ThemeData theme, TutorialStep step) {
    return [
      const SizedBox(height: AppSpacing.medium),
      Text(AppStrings.tutorialMovesTitle, style: theme.textTheme.titleMedium),
      for (final part in step.parts)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.small),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.tutorialPartLabel(part),
                style: theme.textTheme.labelLarge,
              ),
              Text(part.moves.join(' ')),
            ],
          ),
        ),
    ];
  }
}

/// La posizione, la barra per scorrere, i pulsanti e la velocità.
class _Controls extends StatelessWidget {
  const _Controls({required this.player});

  final TutorialPlayer player;

  @override
  Widget build(BuildContext context) {
    final replay = player.replay;
    final playing = player.isPlaying;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.reviewPosition(replay.position, replay.length),
          key: _positionKey,
          textAlign: TextAlign.center,
        ),
        Slider(
          key: _sliderKey,
          value: replay.position.toDouble(),
          max: replay.length.toDouble(),
          divisions: replay.length,
          onChanged: (value) => player.goTo(value.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: _restartKey,
              icon: const Icon(Icons.skip_previous),
              tooltip: AppStrings.reviewRestart,
              onPressed: replay.isAtStart ? null : player.restart,
            ),
            IconButton(
              key: _backKey,
              icon: const Icon(Icons.chevron_left),
              tooltip: AppStrings.reviewStepBack,
              onPressed: replay.isAtStart ? null : player.stepBack,
            ),
            IconButton.filled(
              key: _playKey,
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              tooltip: playing ? AppStrings.reviewPause : AppStrings.reviewPlay,
              onPressed: player.toggle,
            ),
            IconButton(
              key: _forwardKey,
              icon: const Icon(Icons.chevron_right),
              tooltip: AppStrings.reviewStepForward,
              onPressed: replay.isAtEnd ? null : player.stepForward,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          AppStrings.reviewSpeedTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.small),
        SegmentedButton<double>(
          key: _speedKey,
          showSelectedIcon: false,
          segments: [
            for (final speed in TutorialPlayer.speeds)
              ButtonSegment(
                value: speed,
                label: Text(AppStrings.reviewSpeed(speed)),
              ),
          ],
          selected: {player.speed},
          onSelectionChanged: (selection) => player.speed = selection.first,
        ),
      ],
    );
  }
}
