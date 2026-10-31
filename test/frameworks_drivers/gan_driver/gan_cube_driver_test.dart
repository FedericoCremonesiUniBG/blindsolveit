import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_commands.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_driver.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_gan_transport.dart';
import '../../fixtures/gan_i4_capture.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

const _deviceId = 'device-1';
const _deviceName = 'GANi4_prova';

/// I dati del produttore di un cubo GAN: tre byte qualsiasi e il MAC al
/// contrario, nel formato letto da `ganMacFromManufacturerData`.
List<int> _manufacturerPayload(String mac) {
  final bytes = mac.split(':').map((part) => int.parse(part, radix: 16));
  return [0, 0, 0, ...bytes.toList().reversed];
}

void main() {
  final capture = GanI4Capture.load();
  final encrypter = GanEncrypter.forMac(capture.mac);

  late FakeGanTransport transport;
  late GanCubeDriver driver;
  late List<CubeDriverEvent> events;

  setUp(() {
    transport = FakeGanTransport();
    driver = GanCubeDriver(transport);
    events = collect(driver.events);
    addTearDown(driver.dispose);
  });

  // Trova il cubo con la scansione, come farà il gestore della connessione, e
  // si connette. L'identificativo non è un MAC: il MAC sta nei dati del
  // produttore dell'annuncio.
  Future<void> connectCube() async {
    final found = collect(driver.scan());
    transport.findDevice(
      ScannedDevice(
        id: _deviceId,
        name: _deviceName,
        manufacturerData: {0x0001: _manufacturerPayload(capture.mac)},
      ),
    );
    await settle();
    await driver.connect(found.single);
  }

  // Fa arrivare tutti i pacchetti della registrazione.
  Future<void> playCapture() async {
    capture.notifications.forEach(transport.notify);
    await settle();
  }

  // Controlla che l'unico messaggio scritto sia il comando, cifrato.
  void expectSentCommand(GanCommand command) {
    final plain = buildGanGen4Command(command);
    expect(transport.written, hasLength(1));
    expect(transport.written.single, isNot(plain));
    expect(encrypter.decrypt(transport.written.single), plain);
  }

  group('ricerca', () {
    test('scan cerca i dispositivi con il prefisso GAN', () async {
      final found = collect(driver.scan());

      transport.findDevice(
        const ScannedDevice(id: _deviceId, name: _deviceName),
      );
      await settle();

      expect(transport.scanPrefixes, ['GAN']);
      expect(found, [const FoundCube(id: _deviceId, name: _deviceName)]);
    });

    test('la scansione si ferma quando si smette di ascoltare', () async {
      final subscription = driver.scan().listen((_) {});
      expect(transport.isScanning, isTrue);

      await subscription.cancel();

      expect(transport.isScanning, isFalse);
    });
  });

  group('connessione', () {
    test('connect si collega al dispositivo trovato', () async {
      await connectCube();

      expect(transport.calls, ['scan', 'connect $_deviceId']);
      expect(transport.isConnected, isTrue);
    });

    test('il MAC per la cifratura viene dai dati del produttore', () async {
      await connectCube();
      await playCapture();

      expect(events.whereType<MoveReceived>(), isNotEmpty);
    });

    test("senza dati del produttore il MAC è l'identificativo", () async {
      await driver.connect(FoundCube(id: capture.mac, name: _deviceName));
      await playCapture();

      expect(events.whereType<MoveReceived>(), isNotEmpty);
    });

    test('un errore del trasporto diventa CubeConnectionException', () async {
      final failure = StateError('radio spenta');
      transport.connectFailure = failure;

      await expectLater(
        driver.connect(FoundCube(id: capture.mac, name: _deviceName)),
        throwsA(
          isA<CubeConnectionException>().having(
            (e) => e.cause,
            'cause',
            same(failure),
          ),
        ),
      );
    });

    test('una CubeConnectionException del trasporto non è avvolta', () async {
      const failure = CubeConnectionException('cubo occupato');
      transport.connectFailure = failure;

      await expectLater(
        driver.connect(FoundCube(id: capture.mac, name: _deviceName)),
        throwsA(same(failure)),
      );
    });

    test('un MAC non valido fa fallire connect prima del trasporto', () async {
      await expectLater(
        driver.connect(const FoundCube(id: 'xyz', name: _deviceName)),
        throwsA(isA<CubeConnectionException>()),
      );

      expect(transport.calls, isEmpty);
    });
  });

  group('eventi del cubo', () {
    test('le mosse arrivano nei tipi del dominio', () async {
      await connectCube();
      await playCapture();

      final moves = events.whereType<MoveReceived>().toList();
      expect(moves, hasLength(capture.moves.length));
      for (var i = 0; i < moves.length; i++) {
        expect(moves[i].move, readMoves(capture.moves[i].move).single);
        expect(moves[i].cubeTimestamp, capture.moves[i].cubeTimestamp);
        if (i > 0) {
          expect((moves[i].serial - moves[i - 1].serial) & 0xFF, 1);
        }
      }
    });

    test('gli stati coincidono con quelli della registrazione', () async {
      await connectCube();
      await playCapture();

      final states = events.whereType<StateReceived>().toList();
      // Il primo stato è arrivato prima che la libreria originale si mettesse
      // in ascolto, per questo manca tra quelli registrati.
      expect(states, hasLength(capture.facelets.length + 1));
      final facelets = [
        for (final received in states.skip(1))
          kociembaFacelets(
            cp: received.state.cornerPermutation,
            co: received.state.cornerOrientation,
            ep: received.state.edgePermutation,
            eo: received.state.edgeOrientation,
          ),
      ];
      expect(facelets, capture.facelets);
    });

    test('la batteria arriva come BatteryReceived', () async {
      await connectCube();
      await playCapture();

      final battery = events.whereType<BatteryReceived>().single;
      expect(battery.level, capture.batteryLevel);
    });

    test('la cronologia arriva come MoveHistoryReceived', () async {
      await connectCube();

      // La risposta provata sul GAN i4 nella card #35: il primo posto è vuoto.
      transport.notify(
        encrypter.encrypt(hexToBytes('d104a5f963a5${'00' * 12}17b9')),
      );
      await settle();

      final history = events.whereType<MoveHistoryReceived>().single;
      expect(history.moves.map((m) => m.serial), [164, 163, 162, 161, 160]);
      expect(history.moves.map((m) => m.move), readMoves("L' F U' R B'"));
    });

    test('il messaggio del giroscopio non produce eventi', () async {
      await connectCube();

      transport.notify(capture.notifications.first);
      await settle();

      expect(events, isEmpty);
    });

    test('un pacchetto troppo corto è scartato e il flusso continua', () async {
      await connectCube();

      transport.notify(Uint8List(5));
      await playCapture();

      expect(events.whereType<MoveReceived>(), hasLength(capture.moves.length));
    });

    test('prima della connessione i pacchetti sono ignorati', () async {
      await playCapture();

      expect(events, isEmpty);
    });
  });

  group('comandi', () {
    test('requestState manda il comando di stato, cifrato', () async {
      await connectCube();

      await driver.requestState();

      expectSentCommand(GanCommand.requestFacelets);
    });

    test('requestBattery manda il comando di batteria, cifrato', () async {
      await connectCube();

      await driver.requestBattery();

      expectSentCommand(GanCommand.requestBattery);
    });

    test('resetState manda il comando di reset, cifrato', () async {
      await connectCube();

      await driver.resetState();

      expectSentCommand(GanCommand.requestReset);
    });

    test('requestMoveHistory manda la richiesta della cronologia', () async {
      await connectCube();

      await driver.requestMoveHistory(newestSerial: 164, count: 5);

      final plain = buildGanGen4HistoryCommand(newestSerial: 164, count: 5);
      expect(transport.written, hasLength(1));
      expect(transport.written.single, isNot(plain));
      expect(encrypter.decrypt(transport.written.single), plain);
    });

    test('requestMoveHistory senza connessione fallisce', () async {
      await expectLater(
        driver.requestMoveHistory(newestSerial: 164, count: 5),
        throwsA(isA<CubeConnectionException>()),
      );

      expect(transport.written, isEmpty);
    });

    test('requestMoveHistory con troppe mosse lancia RangeError', () async {
      await connectCube();

      await expectLater(
        driver.requestMoveHistory(newestSerial: 164, count: 40),
        throwsRangeError,
      );

      expect(transport.written, isEmpty);
    });

    test('senza connessione i comandi falliscono', () async {
      await expectLater(
        driver.requestState(),
        throwsA(isA<CubeConnectionException>()),
      );

      expect(transport.written, isEmpty);
    });

    test('un errore di scrittura diventa CubeConnectionException', () async {
      final failure = StateError('scrittura rifiutata');
      transport.writeFailure = failure;
      await connectCube();

      await expectLater(
        driver.requestBattery(),
        throwsA(
          isA<CubeConnectionException>().having(
            (e) => e.cause,
            'cause',
            same(failure),
          ),
        ),
      );
    });
  });

  group('disconnessione', () {
    test('disconnect chiude il collegamento e lo segnala una volta', () async {
      await connectCube();

      await driver.disconnect();
      await settle();

      expect(transport.calls.last, 'disconnect');
      expect(events.whereType<DisconnectionDetected>(), hasLength(1));
    });

    test('disconnect senza collegamento non fa niente', () async {
      await driver.disconnect();
      await settle();

      expect(transport.calls, isEmpty);
      expect(events, isEmpty);
    });

    test('se il cubo chiude il collegamento lo segnala una volta', () async {
      await connectCube();

      transport.dropLink();
      await settle();

      expect(events.whereType<DisconnectionDetected>(), hasLength(1));
      await expectLater(
        driver.requestState(),
        throwsA(isA<CubeConnectionException>()),
      );
    });

    test('dopo una disconnessione ci si può collegare di nuovo', () async {
      await connectCube();
      transport.dropLink();
      await settle();

      await connectCube();
      await playCapture();

      expect(events.whereType<MoveReceived>(), hasLength(capture.moves.length));
      expect(events.whereType<DisconnectionDetected>(), hasLength(1));
    });
  });

  group('dispose', () {
    test('dopo dispose gli eventi finiscono e i comandi falliscono', () async {
      await connectCube();

      await driver.dispose();
      await playCapture();

      expect(events, isEmpty);
      await expectLater(driver.events, emitsDone);
      await expectLater(
        driver.requestState(),
        throwsA(isA<CubeConnectionException>()),
      );
    });
  });
}
