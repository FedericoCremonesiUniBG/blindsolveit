import 'dart:async';
import 'dart:typed_data';

import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';

/// Trasporto Bluetooth finto per i test del driver GAN: simula telefono e
/// radio senza Bluetooth.
///
/// Il test lo pilota con [findDevice], [notify] e [dropLink], decide come
/// risponde con [connectFailure] e [writeFailure], e controlla cosa gli è
/// stato chiesto con [calls], [scanPrefixes] e [written].
class FakeGanTransport implements IGanTransport {
  /// Se non è null, `connect` lancia questo errore.
  Object? connectFailure;

  /// Se non è null, `write` lancia questo errore.
  Object? writeFailure;

  /// Le chiamate ricevute, nell'ordine: `scan`, `connect <id>`, `disconnect`.
  final List<String> calls = [];

  /// I prefissi di nome passati a `scan`.
  final List<String> scanPrefixes = [];

  /// I messaggi scritti verso il cubo, così come li ha ricevuti il trasporto.
  final List<Uint8List> written = [];

  /// Vero finché qualcuno ascolta il flusso di `scan`.
  bool isScanning = false;

  /// Vero dopo una `connect` riuscita e fino alla chiusura del collegamento.
  bool isConnected = false;

  late final StreamController<ScannedDevice> _found =
      StreamController<ScannedDevice>.broadcast(
        onListen: () {
          isScanning = true;
        },
        onCancel: () {
          isScanning = false;
        },
      );

  final StreamController<Uint8List> _notifications =
      StreamController<Uint8List>.broadcast();

  final StreamController<void> _disconnections =
      StreamController<void>.broadcast();

  /// Fa trovare [device] a chi sta ascoltando la scansione.
  void findDevice(ScannedDevice device) => _found.add(device);

  /// Fa arrivare [packet] a chi ascolta le notifiche del cubo.
  void notify(Uint8List packet) => _notifications.add(packet);

  /// Simula il collegamento che si chiude, per iniziativa del cubo o dell'app.
  void dropLink() {
    isConnected = false;
    _disconnections.add(null);
  }

  @override
  Stream<ScannedDevice> scan({required String namePrefix}) {
    calls.add('scan');
    scanPrefixes.add(namePrefix);
    return _found.stream;
  }

  @override
  Future<void> connect(String deviceId) async {
    calls.add('connect $deviceId');
    final failure = connectFailure;
    if (failure != null) {
      throw failure;
    }
    isConnected = true;
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    if (isConnected) {
      dropLink();
    }
  }

  @override
  Stream<Uint8List> get notifications => _notifications.stream;

  @override
  Stream<void> get disconnections => _disconnections.stream;

  @override
  Future<void> write(Uint8List message) async {
    final failure = writeFailure;
    if (failure != null) {
      throw failure;
    }
    written.add(message);
  }
}
