import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_driver.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _r = Move(Face.right, Turn.clockwise);

// Questi test provano il driver finto, usato al posto del cubo nei test del
// connettore e del gestore della connessione, visto attraverso ICubeDriver. I
// comportamenti verificati sono quelli che il driver GAN (card #29) deve
// rispettare.
void main() {
  late FakeCubeDriver fake;
  late ICubeDriver driver;

  setUp(() {
    fake = FakeCubeDriver();
    driver = fake;
  });

  group('scansione', () {
    test('parte con chi ascolta e si ferma quando smette', () async {
      expect(fake.isScanning, isFalse);

      final subscription = driver.scan().listen((_) {});
      expect(fake.isScanning, isTrue);

      await subscription.cancel();
      expect(fake.isScanning, isFalse);
    });

    test('consegna i cubi trovati', () async {
      final found = <FoundCube>[];
      final subscription = driver.scan().listen(found.add);

      fake.findCube(_cube);
      await settle();

      expect(found, [_cube]);
      await subscription.cancel();
    });
  });

  group('connessione', () {
    test('se fallisce lancia CubeConnectionException', () async {
      fake.connectFailure = const CubeConnectionException('cubo occupato');

      await expectLater(
        driver.connect(_cube),
        throwsA(isA<CubeConnectionException>()),
      );
      expect(fake.isConnected, isFalse);
    });

    test("chiusa dall'app manda DisconnectionDetected", () async {
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      await driver.connect(_cube);
      expect(fake.isConnected, isTrue);
      await driver.disconnect();
      await settle();

      expect(fake.isConnected, isFalse);
      expect(received.single, isA<DisconnectionDetected>());
      await subscription.cancel();
    });

    test('se il cubo cade manda DisconnectionDetected', () async {
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      await driver.connect(_cube);
      fake.dropConnection();
      await settle();

      expect(fake.isConnected, isFalse);
      expect(received.single, isA<DisconnectionDetected>());
      await subscription.cancel();
    });
  });

  group('eventi', () {
    test("arrivano a chi ascolta nell'ordine in cui sono emessi", () async {
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      fake
        ..emit(const BatteryReceived(level: 80))
        ..emit(const MoveReceived(serial: 1, move: _r, cubeTimestamp: 500));
      await settle();

      expect(received, hasLength(2));
      expect(received[0], isA<BatteryReceived>());
      expect(received[1], isA<MoveReceived>());
      await subscription.cancel();
    });
  });

  group('richieste', () {
    test('requestState risponde con lo stato configurato', () async {
      final state = CubeState.solved.apply(_r);
      fake.stateReply = StateReceived(serial: 3, state: state);
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      await driver.requestState();
      await settle();

      final reply = received.whereType<StateReceived>().single;
      expect(reply.serial, 3);
      expect(reply.state, state);
      await subscription.cancel();
    });

    test('requestState senza risposta configurata non manda eventi', () async {
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      await driver.requestState();
      await settle();

      expect(received, isEmpty);
      await subscription.cancel();
    });

    test('requestMoveHistory risponde con la cronologia configurata', () async {
      const reply = [HistoryMove(serial: 9, move: _r)];
      fake.historyReply = reply;
      final received = <CubeDriverEvent>[];
      final subscription = driver.events.listen(received.add);

      await driver.requestMoveHistory(newestSerial: 9, count: 2);
      await settle();

      expect(fake.calls, ['requestMoveHistory 9 2']);
      expect(received.whereType<MoveHistoryReceived>().single.moves, reply);
      await subscription.cancel();
    });

    test('requestMoveHistory può fallire come le altre richieste', () async {
      fake.historyFailure = const CubeConnectionException('cubo occupato');

      await expectLater(
        driver.requestMoveHistory(newestSerial: 9, count: 2),
        throwsA(isA<CubeConnectionException>()),
      );
    });

    test("le richieste restano registrate nell'ordine", () async {
      await driver.connect(_cube);
      await driver.requestState();
      await driver.requestBattery();
      await driver.resetState();
      await driver.disconnect();

      expect(fake.calls, [
        'connect GANi4_prova',
        'requestState',
        'requestBattery',
        'resetState',
        'disconnect',
      ]);
    });
  });
}
