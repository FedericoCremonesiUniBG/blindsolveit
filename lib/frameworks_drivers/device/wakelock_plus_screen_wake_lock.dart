import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:blindsolveit/use_cases/interfaces/i_screen_wake_lock.dart';

/// Il blocco dello schermo con il plugin `wakelock_plus`. È l'unico punto
/// dell'app che lo conosce.
///
/// Il plugin non chiede permessi su Android. Le richieste passano da un canale
/// verso il telefono: nei test sul computer non c'è nessun telefono, quindi i
/// test usano un blocco finto e questa classe si prova sul telefono.
class WakelockPlusScreenWakeLock implements IScreenWakeLock {
  /// Crea il blocco. Non fa niente finché non si chiama [enable] o
  /// [disable].
  const WakelockPlusScreenWakeLock();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}
