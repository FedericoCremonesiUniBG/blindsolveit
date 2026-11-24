import 'package:flutter/material.dart' hide Orientation;

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/interface_adapters/presenters/orientation_choice.dart';

/// La chiave della rotella della faccia in alto, per ritrovarla nei test.
const orientationTopWheelKey = ValueKey('orientation-wheel-top');

/// La chiave della rotella della faccia davanti, per ritrovarla nei test.
const orientationFrontWheelKey = ValueKey('orientation-wheel-front');

/// L'altezza di una voce di una rotella: un'unità di scorrimento (i test
/// spostano la rotella di tante voci quante unità).
const double orientationWheelItemExtent = 44;

/// Quante voci si vedono insieme su una rotella.
const int _visibleItems = 3;

/// La scelta dell'orientamento del cubo: due rotelle, come l'ora di una sveglia
/// digitale, una per la faccia in alto e una per quella davanti, con sotto il
/// nome dell'orientamento scelto.
///
/// Le facce sono i colori dei centri di un cubo con i colori standard. Se una
/// faccia è in alto, davanti non compaiono né lei né la sua opposta (le regole
/// sono di [OrientationChoice]). [onChanged] è chiamata a ogni voce che la
/// rotella attraversa, con l'orientamento che ne risulta.
class OrientationWheels extends StatelessWidget {
  const OrientationWheels({
    required this.label,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  /// La domanda sopra le rotelle.
  final String label;

  /// L'orientamento scelto.
  final Orientation selected;

  final ValueChanged<Orientation> onChanged;

  @override
  Widget build(BuildContext context) {
    final choice = OrientationChoice.of(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label),
        const SizedBox(height: AppSpacing.small),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _WheelWithCaption(
                caption: AppStrings.orientationWheelTop,
                wheel: FaceWheel(
                  key: orientationTopWheelKey,
                  faces: OrientationChoice.topFaces,
                  selected: choice.top,
                  onSelected: (face) =>
                      onChanged(choice.withTop(face).orientation),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.medium),
            Expanded(
              child: _WheelWithCaption(
                caption: AppStrings.orientationWheelFront,
                wheel: FaceWheel(
                  key: orientationFrontWheelKey,
                  faces: choice.frontFaces,
                  selected: choice.front,
                  onSelected: (face) =>
                      onChanged(choice.withFront(face).orientation),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          orientationLabel(selected),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ],
    );
  }
}

/// Una rotella con il suo nome sopra.
class _WheelWithCaption extends StatelessWidget {
  const _WheelWithCaption({required this.caption, required this.wheel});

  final String caption;
  final Widget wheel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          caption,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.small),
        wheel,
      ],
    );
  }
}

/// Una rotella con i colori di alcune facce: si fa scorrere e la voce che si
/// ferma nella fascia al centro è quella scelta. Si vedono tre voci, quella
/// scelta al centro e le altre sfumate.
///
/// La rotella parte dalla voce [selected] e la ferma sempre su una voce intera.
/// Se [selected] cambia da fuori, per esempio perché è stata scelta un'altra
/// orientazione, la rotella si sposta da sola (a meno che l'utente la stia
/// facendo scorrere); se cambiano solo i colori di [faces], restando [selected]
/// allo stesso posto, la rotella non si muove. [onSelected] è chiamata con la
/// faccia di ogni voce che la rotella attraversa, e non quando è la rotella a
/// spostarsi da sola.
class FaceWheel extends StatefulWidget {
  const FaceWheel({
    required this.faces,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Le facce della rotella, una per voce, nell'ordine in cui compaiono.
  final List<Face> faces;

  /// La faccia scelta: deve essere una di [faces].
  final Face selected;

  final ValueChanged<Face> onSelected;

  @override
  State<FaceWheel> createState() => _FaceWheelState();
}

class _FaceWheelState extends State<FaceWheel> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(
        initialItem: widget.faces.indexOf(widget.selected),
      );

  /// Vero mentre è la rotella a spostarsi da sola.
  bool _moving = false;

  @override
  void didUpdateWidget(FaceWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.hasClients &&
        !_controller.position.isScrollingNotifier.value &&
        _controller.selectedItem != widget.faces.indexOf(widget.selected)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _moveToSelected());
    }
  }

  /// Porta la rotella sulla voce scelta, senza dirlo a [FaceWheel.onSelected].
  void _moveToSelected() {
    final target = widget.faces.indexOf(widget.selected);
    if (!mounted || !_controller.hasClients || target < 0) {
      return;
    }
    _moving = true;
    _controller.jumpToItem(target);
    _moving = false;
  }

  void _selectedItemChanged(int index) {
    if (!_moving && index >= 0 && index < widget.faces.length) {
      widget.onSelected(widget.faces[index]);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: orientationWheelItemExtent * _visibleItems,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // La fascia della voce scelta, dietro la rotella.
          SizedBox(
            width: double.infinity,
            height: orientationWheelItemExtent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(AppSpacing.small),
              ),
            ),
          ),
          ListWheelScrollView(
            controller: _controller,
            itemExtent: orientationWheelItemExtent,
            physics: const FixedExtentScrollPhysics(),
            diameterRatio: 1.8,
            overAndUnderCenterOpacity: 0.5,
            onSelectedItemChanged: _selectedItemChanged,
            children: [
              for (final face in widget.faces)
                Center(
                  child: Text(
                    faceColorTitle(face),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
