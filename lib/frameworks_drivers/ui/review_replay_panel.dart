import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_touch_rotation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

/// La riproduzione della solve sulla vista 3D, con i suoi comandi: il cubo, la
/// posizione con una barra per scorrerla, i pulsanti per tornare all'inizio,
/// andare indietro e avanti di una mossa e far partire o fermare la
/// riproduzione, la scelta della velocità e le rotazioni della vista.
///
/// Non decide niente: il cubo è quello di [renderer], i comandi vanno al
/// [player] e le rotazioni al [presenter], che governa la stessa scena. Chi la
/// usa crea e chiude renderer, presenter e lettore, perché anche altre parti
/// della schermata (i blocchi delle mosse) portano la riproduzione a un punto.
/// La scena è una sola e privata della revisione: non è quella del cubo
/// connesso. Senza mosse mostra solo il cubo dopo lo scramble e una riga che
/// lo dice.
class ReviewReplayPanel extends StatelessWidget {
  const ReviewReplayPanel({
    required this.renderer,
    required this.presenter,
    required this.player,
    super.key,
  });

  /// La larghezza massima del cubo: più piccolo di quello della vista dal
  /// vivo, perché sotto ci stanno ancora i comandi.
  static const cubeMaxWidth = 320.0;

  final Cube3DRenderer renderer;
  final Cube3DPresenter presenter;
  final ReplayPlayer player;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.reviewReplayTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.small),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: cubeMaxWidth),
            child: CubeTouchRotation(
              onRotate: presenter.rotateView,
              child: Cube3DRendererView(renderer: renderer),
            ),
          ),
        ),
        if (player.length == 0)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.small),
            child: Text(AppStrings.reviewNoMoves, textAlign: TextAlign.center),
          )
        else
          ListenableBuilder(
            listenable: player,
            builder: (context, child) => _Controls(player: player),
          ),
        const SizedBox(height: AppSpacing.small),
        // Come nella vista dal vivo: a ogni rotazione la scena cambia e
        // avvisa, e basta ascoltarla per sapere se il ripristino serve.
        ListenableBuilder(
          listenable: renderer,
          builder: (context, child) {
            return ViewRotationControls(
              isTurned: presenter.isViewTurned,
              onRotate: presenter.rotateView,
              onReset: presenter.resetView,
            );
          },
        ),
      ],
    );
  }
}

/// La posizione, la barra per scorrere, i pulsanti e la velocità.
class _Controls extends StatelessWidget {
  const _Controls({required this.player});

  final ReplayPlayer player;

  @override
  Widget build(BuildContext context) {
    final playing = player.isPlaying;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.reviewPosition(player.position, player.length),
          key: const ValueKey('review-position'),
          textAlign: TextAlign.center,
        ),
        Slider(
          key: const ValueKey('review-slider'),
          value: player.position.toDouble(),
          max: player.length.toDouble(),
          divisions: player.length,
          onChanged: (value) => player.goTo(value.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: const ValueKey('review-restart'),
              icon: const Icon(Icons.skip_previous),
              tooltip: AppStrings.reviewRestart,
              onPressed: player.isAtStart ? null : player.restart,
            ),
            IconButton(
              key: const ValueKey('review-back'),
              icon: const Icon(Icons.chevron_left),
              tooltip: AppStrings.reviewStepBack,
              onPressed: player.isAtStart ? null : player.stepBack,
            ),
            IconButton.filled(
              key: const ValueKey('review-play'),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              tooltip: playing ? AppStrings.reviewPause : AppStrings.reviewPlay,
              onPressed: player.toggle,
            ),
            IconButton(
              key: const ValueKey('review-forward'),
              icon: const Icon(Icons.chevron_right),
              tooltip: AppStrings.reviewStepForward,
              onPressed: player.isAtEnd ? null : player.stepForward,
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
          key: const ValueKey('review-speed'),
          showSelectedIcon: false,
          segments: [
            for (final speed in ReplayPlayer.speeds)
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
