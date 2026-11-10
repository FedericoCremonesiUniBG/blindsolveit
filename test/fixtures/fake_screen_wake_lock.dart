import 'package:blindsolveit/use_cases/interfaces/i_screen_wake_lock.dart';

/// Blocco finto dello schermo, per i test: ricorda se è acceso e cosa gli è
/// stato chiesto, senza toccare il telefono.
///
/// Il test decide se le richieste falliscono con [enableFailure] e
/// [disableFailure], e controlla cosa è stato chiesto con [calls] e [isOn].
class FakeScreenWakeLock implements IScreenWakeLock {
  /// Se non è null, `enable` lancia questo errore.
  Object? enableFailure;

  /// Se non è null, `disable` lancia questo errore.
  Object? disableFailure;

  /// Le chiamate ricevute, nell'ordine: `enable` e `disable`, anche quelle
  /// che sono fallite.
  final List<String> calls = [];

  bool _isOn = false;

  /// Vero se l'ultima richiesta riuscita è stata `enable`.
  bool get isOn => _isOn;

  @override
  Future<void> enable() async {
    calls.add('enable');
    final failure = enableFailure;
    if (failure != null) {
      throw failure;
    }
    _isOn = true;
  }

  @override
  Future<void> disable() async {
    calls.add('disable');
    final failure = disableFailure;
    if (failure != null) {
      throw failure;
    }
    _isOn = false;
  }
}
