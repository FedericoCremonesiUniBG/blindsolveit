import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_gesture_reader.dart';

/// Lascia girare il cubo con le dita: sta sopra la vista 3D e dà a [onRotate]
/// la rotazione della vista che il gesto chiede ([CubeGestureReader]).
///
/// Uno scorrimento con un dito in orizzontale dà `y` o `y'`, in verticale `x` o
/// `x'`, e una torsione con due dita dà `z` o `z'`. Ogni gesto è un quarto di
/// giro, e per un altro serve un altro gesto.
///
/// Il gesto si legge in un'area al centro del cubo, grande [areaFraction] del
/// suo lato (di solito meno del cubo disegnato). Con il dito in quell'area la
/// pagina non scorre: appena il dito si sposta di più della tolleranza del
/// dispositivo, l'area prende il gesto, prima che lo scorrimento della pagina
/// possa farlo. Fuori dall'area, anche se sul cubo, la pagina scorre come
/// sempre. Un gesto che parte nell'area può uscirne senza perdersi.
///
/// Un tocco senza spostamento non è un gesto del cubo e passa a quello che sta
/// sotto: in memo ed esecuzione chiude il tentativo, anche se cade sul cubo.
///
/// Non conosce il presenter: chi la usa collega [onRotate] a `rotateView`, come
/// per i pulsanti di `ViewRotationControls`.
class CubeTouchRotation extends StatefulWidget {
  const CubeTouchRotation({
    required this.onRotate,
    required this.child,
    this.areaFraction = defaultAreaFraction,
    super.key,
  }) : assert(areaFraction > 0 && areaFraction <= 1);

  /// Quanto del lato del cubo è area dei gesti, se non si dice altro. Il cubo
  /// disegnato ne occupa circa otto decimi: sei decimi stanno dentro il cubo e
  /// lasciano ai lati e sopra e sotto un margine da cui scorrere la pagina.
  static const defaultAreaFraction = 0.6;

  /// Chiamata quando un gesto chiede una rotazione, con il suo asse e il suo
  /// giro.
  final void Function(RotationAxis axis, Turn turn) onRotate;

  /// Il cubo che reagisce ai gesti.
  final Widget child;

  /// La parte del lato del cubo che legge i gesti, da 0 (esclusa) a 1. L'area è
  /// un quadrato al centro.
  final double areaFraction;

  @override
  State<CubeTouchRotation> createState() => _CubeTouchRotationState();
}

class _CubeTouchRotationState extends State<CubeTouchRotation> {
  final _reader = CubeGestureReader();

  void _onDown(PointerDownEvent event) {
    _reader.down(event.pointer, event.position);
  }

  void _onMove(PointerMoveEvent event) {
    final move = _reader.move(event.pointer, event.position);
    if (move != null) widget.onRotate(move.axis, move.turn);
  }

  void _onEnd(PointerEvent event) {
    _reader.up(event.pointer);
  }

  @override
  Widget build(BuildContext context) {
    // La stessa tolleranza che usa lo scorrimento della pagina: l'area prende
    // il gesto quando il dito l'ha superata, e non prima.
    final slop = MediaQuery.of(context).gestureSettings.touchSlop ?? kTouchSlop;
    return Stack(
      // Il cubo ha le misure che avrebbe senza lo strato dei gesti, e quello
      // che disegna fuori dalla sua scatola non si taglia.
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: FractionallySizedBox(
            widthFactor: widget.areaFraction,
            heightFactor: widget.areaFraction,
            child: Listener(
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onEnd,
              onPointerCancel: _onEnd,
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  _MoveClaimRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        _MoveClaimRecognizer
                      >(_MoveClaimRecognizer.new, (recognizer) {
                        recognizer.slop = slop;
                      }),
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Un riconoscitore che serve solo a vincere sullo scorrimento della pagina.
///
/// Non fa niente con il gesto (i gesti li legge il [Listener] dell'area): si
/// prende il gesto, e con lui tutte le dita appoggiate, appena un dito si
/// sposta di più di [slop]. Prima che il dito si sposti resta fuori dalla
/// contesa, e se il dito si solleva senza essersi spostato la lascia: così un
/// tocco arriva a chi sta sotto, per esempio alla schermata del tentativo che
/// con un tocco si chiude.
///
/// Deve avere la stessa tolleranza dello scorrimento della pagina, perché a
/// parità di spostamento vince il riconoscitore più vicino al dito, cioè
/// questo. Un dito che arriva quando il gesto è già suo è suo subito.
final class _MoveClaimRecognizer extends OneSequenceGestureRecognizer {
  /// Di quanto si deve spostare un dito, in pixel logici, perché il gesto sia
  /// dell'area.
  double slop = kTouchSlop;

  /// Dove si è appoggiato ogni dito ancora giù.
  final Map<int, Offset> _downAt = {};

  /// Vero se il gesto in corso è già dell'area.
  bool _claimed = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    _downAt[event.pointer] = event.position;
    if (_claimed) resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      final downAt = _downAt[event.pointer];
      if (!_claimed &&
          downAt != null &&
          (event.position - downAt).distance > slop) {
        _claimed = true;
        resolve(GestureDisposition.accepted);
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _downAt.remove(event.pointer);
      // Se il gesto non è dell'area, il dito la lascia senza averlo preso.
      resolvePointer(event.pointer, GestureDisposition.rejected);
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _claimed = false;
    _downAt.clear();
  }

  @override
  String get debugDescription => 'move claim';
}
