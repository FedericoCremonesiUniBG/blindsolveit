import 'dart:async';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';

/// Il trasporto Bluetooth vero di [IGanTransport], sopra universal_ble.
///
/// Riprende le operazioni che le schermate di prova (card #7 e #13) facevano a
/// mano: scansione con filtro sul nome, collegamento, scoperta dei servizi,
/// iscrizione alle notifiche e scrittura dei comandi. Parla con la radio del
/// telefono, quindi non ha test automatici: si prova sul cubo (card #34).
class UniversalBleGanTransport implements IGanTransport {
  final StreamController<Uint8List> _notifications =
      StreamController<Uint8List>.broadcast();
  final StreamController<void> _disconnections =
      StreamController<void>.broadcast();

  String? _deviceId;
  StreamSubscription<Uint8List>? _valueSubscription;
  StreamSubscription<bool>? _connectionSubscription;

  @override
  Stream<ScannedDevice> scan({required String namePrefix}) {
    StreamSubscription<BleDevice>? subscription;
    late final StreamController<ScannedDevice> controller;
    controller = StreamController<ScannedDevice>(
      onListen: () async {
        try {
          await UniversalBle.requestPermissions();
          subscription = UniversalBle.scanStream.listen(
            (device) => controller.add(_toScannedDevice(device)),
          );
          await UniversalBle.startScan(
            scanFilter: ScanFilter(withNamePrefix: [namePrefix]),
          );
        } catch (error, stackTrace) {
          controller.addError(error, stackTrace);
        }
      },
      onCancel: () async {
        await subscription?.cancel();
        await UniversalBle.stopScan();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> connect(String deviceId) async {
    await _stopListening();
    _deviceId = deviceId;
    // Gli ascolti partono prima della connessione, così non si perde nulla di
    // ciò che il cubo manda appena è collegato.
    _valueSubscription = UniversalBle.characteristicValueStream(
      deviceId,
      GanGen4.stateCharacteristic,
    ).listen(_notifications.add);
    _connectionSubscription = UniversalBle.connectionStream(deviceId)
        .listen(_onConnectionChange);
    await UniversalBle.connect(deviceId);
    await UniversalBle.discoverServices(deviceId);
    await UniversalBle.subscribeNotifications(
      deviceId,
      GanGen4.service,
      GanGen4.stateCharacteristic,
    );
  }

  @override
  Future<void> disconnect() async {
    final deviceId = _deviceId;
    if (deviceId == null) {
      return;
    }
    await UniversalBle.disconnect(deviceId);
  }

  @override
  Stream<Uint8List> get notifications => _notifications.stream;

  @override
  Stream<void> get disconnections => _disconnections.stream;

  @override
  Future<void> write(Uint8List message) async {
    final deviceId = _deviceId;
    if (deviceId == null) {
      throw StateError('Nessun cubo collegato');
    }
    try {
      await UniversalBle.write(
        deviceId,
        GanGen4.service,
        GanGen4.commandCharacteristic,
        message,
      );
    } catch (_) {
      // Se la caratteristica non accetta la scrittura con risposta si riprova
      // senza risposta; un errore vero (cubo scollegato) esce dal secondo
      // tentativo.
      await UniversalBle.write(
        deviceId,
        GanGen4.service,
        GanGen4.commandCharacteristic,
        message,
        withoutResponse: true,
      );
    }
  }

  /// Smette di ascoltare la radio e chiude i flussi. Non chiude il
  /// collegamento con il cubo: per quello c'è [disconnect].
  Future<void> dispose() async {
    await _stopListening();
    await _notifications.close();
    await _disconnections.close();
  }

  void _onConnectionChange(bool connected) {
    if (!connected) {
      _disconnections.add(null);
    }
  }

  Future<void> _stopListening() async {
    await _valueSubscription?.cancel();
    await _connectionSubscription?.cancel();
    _valueSubscription = null;
    _connectionSubscription = null;
  }

  ScannedDevice _toScannedDevice(BleDevice device) {
    return ScannedDevice(
      id: device.deviceId,
      name: device.name ?? '',
      manufacturerData: {
        for (final data in device.manufacturerDataList)
          data.companyId: data.payload,
      },
    );
  }
}
