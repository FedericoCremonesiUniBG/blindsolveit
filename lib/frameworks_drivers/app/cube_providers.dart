import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_driver.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/universal_ble_gan_transport.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_presenter.dart';
import 'package:blindsolveit/interface_adapters/smart_cube_connector.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

// I provider collegano ogni interfaccia alla classe che la realizza, in un
// solo punto dell'app. Ognuno crea il suo oggetto una volta sola, quando
// qualcuno lo legge per la prima volta, e lo tiene finché vive il
// ProviderScope (nei test, il ProviderContainer). Alla chiusura ogni oggetto
// smette di ascoltare e chiude i suoi flussi, ma la connessione con il cubo
// non viene chiusa: per quella c'è `disconnect`.
//
// I test sostituiscono un anello della catena con `overrideWithValue`: i
// provider più in alto usano la versione finta, e quelli più in basso non
// vengono nemmeno creati.

/// Il trasporto Bluetooth vero del driver GAN. È l'unico punto dell'app in cui
/// si crea [UniversalBleGanTransport].
final ganTransportProvider = Provider<IGanTransport>((ref) {
  final transport = UniversalBleGanTransport();
  ref.onDispose(transport.dispose);
  return transport;
});

/// Il driver del cubo: [GanCubeDriver] sopra il trasporto. Il tipo è
/// l'interfaccia [ICubeDriver], così chi lo legge non conosce la marca.
final cubeDriverProvider = Provider<ICubeDriver>((ref) {
  final driver = GanCubeDriver(ref.watch(ganTransportProvider));
  ref.onDispose(driver.dispose);
  return driver;
});

/// Il cubo visto dai casi d'uso: [SmartCubeConnector] sopra il driver.
final cubeConnectionProvider = Provider<ICubeConnection>((ref) {
  final connection = SmartCubeConnector(ref.watch(cubeDriverProvider));
  ref.onDispose(connection.dispose);
  return connection;
});

/// Il caso d'uso della connessione al cubo. Lo legge il presenter della
/// connessione (card #32).
final connectionManagerProvider = Provider<ConnectionManager>((ref) {
  final manager = ConnectionManager(ref.watch(cubeConnectionProvider));
  ref.onDispose(manager.dispose);
  return manager;
});

/// Il presenter della connessione, che la schermata di connessione legge.
final connectionPresenterProvider = Provider<ConnectionPresenter>((ref) {
  final presenter = ConnectionPresenter(ref.watch(connectionManagerProvider));
  ref.onDispose(presenter.dispose);
  return presenter;
});
