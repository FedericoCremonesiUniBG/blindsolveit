import 'dart:async';
import 'dart:typed_data';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_commands.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_gen4_parser.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_mac.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Il driver del GAN i4 (protocollo Gen4): realizza [ICubeDriver] mettendo
/// insieme il trasporto Bluetooth, la cifratura, la lettura dei messaggi e i
/// comandi già tradotti dalle card #9-#14.
///
/// Del Bluetooth si occupa [IGanTransport]; qui restano le cose proprie del
/// cubo: ricavare il MAC da cui dipende la chiave, cifrare e decifrare, e
/// trasformare i messaggi del cubo negli eventi del dominio
/// ([CubeDriverEvent]).
class GanCubeDriver implements ICubeDriver {
  /// Crea il driver e si mette in ascolto di notifiche e disconnessioni di
  /// [transport], così gli eventi sono validi per tutta la vita del driver.
  GanCubeDriver(this._transport) {
    _notificationSubscription = _transport.notifications.listen(
      _onNotification,
    );
    _disconnectionSubscription = _transport.disconnections.listen(
      (_) => _onLinkClosed(),
    );
  }

  final IGanTransport _transport;
  late final StreamSubscription<Uint8List> _notificationSubscription;
  late final StreamSubscription<void> _disconnectionSubscription;

  final StreamController<CubeDriverEvent> _events =
      StreamController<CubeDriverEvent>.broadcast();

  /// Il MAC letto dall'annuncio di ogni cubo trovato, per identificativo.
  final Map<String, String> _macs = {};

  GanEncrypter? _encrypter;
  bool _connected = false;

  @override
  Stream<FoundCube> scan() {
    return _transport.scan(namePrefix: GanGen4.namePrefix).map(_toFoundCube);
  }

  @override
  Future<void> connect(FoundCube cube) async {
    _encrypter = _encrypterFor(cube);
    await _guard(
      'Connessione al cubo non riuscita',
      () => _transport.connect(cube.id),
    );
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    if (!_connected) {
      return;
    }
    try {
      await _transport.disconnect();
    } finally {
      _onLinkClosed();
    }
  }

  @override
  Stream<CubeDriverEvent> get events => _events.stream;

  @override
  Future<void> requestState() => _send(GanCommand.requestFacelets);

  @override
  Future<void> requestBattery() => _send(GanCommand.requestBattery);

  @override
  Future<void> resetState() => _send(GanCommand.requestReset);

  @override
  Future<void> requestMoveHistory({
    required int newestSerial,
    required int count,
  }) async {
    await _sendMessage(
      buildGanGen4HistoryCommand(newestSerial: newestSerial, count: count),
    );
  }

  /// Smette di ascoltare il trasporto e chiude gli eventi; da qui in poi i
  /// comandi falliscono. Non chiude la connessione con il cubo: per quella
  /// c'è [disconnect].
  Future<void> dispose() async {
    _connected = false;
    await _notificationSubscription.cancel();
    await _disconnectionSubscription.cancel();
    await _events.close();
  }

  /// Ricorda il MAC dell'annuncio, se c'è, perché serve alla connessione.
  FoundCube _toFoundCube(ScannedDevice device) {
    for (final data in device.manufacturerData.entries) {
      final mac = ganMacFromManufacturerData(data.key, data.value);
      if (mac != null) {
        _macs[device.id] = mac;
        break;
      }
    }
    return FoundCube(id: device.id, name: device.name);
  }

  /// La cifratura del cubo. Il MAC è quello dell'annuncio; se manca vale
  /// l'identificativo, che su Android è il MAC stesso.
  GanEncrypter _encrypterFor(FoundCube cube) {
    try {
      return GanEncrypter.forMac(_macs[cube.id] ?? cube.id);
    } catch (error) {
      throw CubeConnectionException(
        'Indirizzo del cubo non valido',
        cause: error,
      );
    }
  }

  Future<void> _send(GanCommand command) {
    return _sendMessage(buildGanGen4Command(command));
  }

  /// Cifra il messaggio in chiaro [plain] e lo scrive verso il cubo.
  Future<void> _sendMessage(Uint8List plain) async {
    final encrypter = _encrypter;
    if (!_connected || encrypter == null) {
      throw const CubeConnectionException('Cubo non connesso');
    }
    final message = encrypter.encrypt(plain);
    await _guard(
      'Invio del comando al cubo non riuscito',
      () => _transport.write(message),
    );
  }

  /// Esegue [action]; un errore che non è già [CubeConnectionException] viene
  /// avvolto in una, con l'errore originale come causa.
  Future<void> _guard(String message, Future<void> Function() action) async {
    try {
      await action();
    } on CubeConnectionException {
      rethrow;
    } catch (error) {
      throw CubeConnectionException(message, cause: error);
    }
  }

  void _onNotification(Uint8List packet) {
    final encrypter = _encrypter;
    if (encrypter == null) {
      return;
    }
    final List<CubeDriverEvent> events;
    try {
      events = [
        for (final event in parseGanGen4Message(encrypter.decrypt(packet)))
          _toDriverEvent(event),
      ];
    } on ArgumentError {
      // Un pacchetto troppo corto o con uno stato impossibile non deve
      // fermare il flusso: si scarta e si aspetta il successivo.
      return;
    }
    for (final event in events) {
      _events.add(event);
    }
  }

  /// Gli eventi del cubo nei tipi del dominio. La faccia del protocollo (0-5,
  /// nell'ordine U, R, F, D, L, B) è l'indice di [Face].
  CubeDriverEvent _toDriverEvent(GanCubeEvent event) {
    return switch (event) {
      GanMoveEvent move => MoveReceived(
        serial: move.serial,
        move: _toMove(move.face, move.direction),
        cubeTimestamp: move.cubeTimestamp,
      ),
      GanMoveHistoryEvent history => MoveHistoryReceived([
        for (final move in history.moves)
          HistoryMove(
            serial: move.serial,
            move: _toMove(move.face, move.direction),
          ),
      ]),
      GanFaceletsEvent facelets => StateReceived(
        serial: facelets.serial,
        state: CubeState(
          cornerPermutation: facelets.cp,
          cornerOrientation: facelets.co,
          edgePermutation: facelets.ep,
          edgeOrientation: facelets.eo,
        ),
      ),
      GanBatteryEvent battery => BatteryReceived(level: battery.level),
    };
  }

  /// La mossa nei tipi del dominio, da faccia e verso del protocollo.
  Move _toMove(int face, int direction) {
    return Move(
      Face.values[face],
      direction == 1 ? Turn.counterclockwise : Turn.clockwise,
    );
  }

  /// Segnala la fine del collegamento, una sola volta per collegamento: la
  /// chiusura voluta dall'app arriva sia da [disconnect] sia dal trasporto.
  void _onLinkClosed() {
    if (!_connected) {
      return;
    }
    _connected = false;
    _events.add(const DisconnectionDetected());
  }
}
