import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/transcription_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
/// U e D si scambiano, R e L si scambiano, F e B restano.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late MoveTranscriptionService service;
  late TranscriptionPresenter presenter;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    service = MoveTranscriptionService(manager);
    presenter = TranscriptionPresenter(service);
    addTearDown(manager.dispose);
    addTearDown(service.dispose);
    addTearDown(presenter.dispose);
  });

  Future<void> connectCube() async {
    await manager.connect(_cube);
    await settle();
  }

  /// Le mosse di [notation] eseguite sul cubo, una dopo l'altra, a quarti di
  /// giro come le comunica il cubo.
  Future<void> emit(String notation, {int from = 1000}) async {
    var timestamp = from;
    for (final move in quarterTurns(readMoves(notation))) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  /// Connette il cubo, avvia la trascrizione col presenter, esegue
  /// [notation] e la chiude.
  Future<void> record(String notation) async {
    await connectCube();
    presenter.start();
    await emit(notation);
    presenter.finish();
    await settle();
  }

  group('TranscriptionPresenter: stato', () {
    test("all'inizio è a riposo, vuoto e con l'orientamento standard", () {
      final state = presenter.state;

      expect(state.phase, TranscriptionPhase.idle);
      expect(state.orientation, Orientation.standard);
      expect(state.text, '');
      expect(state.moveCount, 0);
      expect(state.cubeNotConnected, isFalse);
      expect(state.stoppedByDisconnection, isFalse);
    });

    test("porta l'orientamento con cui il servizio è partito", () {
      final other = MoveTranscriptionService(
        manager,
        initialOrientation: _yellowTop(),
      );
      addTearDown(other.dispose);
      final otherPresenter = TranscriptionPresenter(other);
      addTearDown(otherPresenter.dispose);

      expect(otherPresenter.state.orientation, _yellowTop());
    });

    test('segue le mosse mentre arrivano, unite per faccia', () async {
      await connectCube();
      presenter.start();

      await emit('R');
      expect(presenter.state.text, 'R');
      expect(presenter.state.moveCount, 1);

      await emit('R', from: 2000);
      expect(presenter.state.text, 'R2');
      expect(presenter.state.moveCount, 1);

      await emit("U F'", from: 3000);
      expect(presenter.state.text, "R2 U F'");
      expect(presenter.state.moveCount, 3);
    });

    test("scrive le mosse con i nomi dell'orientamento scelto", () async {
      await connectCube();
      presenter.chooseOrientation(_yellowTop());
      await settle();
      presenter.start();

      await emit("D L D' L'");

      expect(presenter.state.orientation, _yellowTop());
      expect(presenter.state.text, "U R U' R'");
    });

    test('a trascrizione finita le mosse nuove non contano', () async {
      await record('R U');

      await emit('F', from: 5000);

      expect(presenter.state.phase, TranscriptionPhase.finished);
      expect(presenter.state.text, 'R U');
    });
  });

  group('TranscriptionPresenter: avvio', () {
    test('a cubo connesso la trascrizione parte', () async {
      await connectCube();

      presenter.start();

      expect(presenter.state.phase, TranscriptionPhase.recording);
      expect(presenter.state.cubeNotConnected, isFalse);
    });

    test('a cubo non connesso non parte e lo stato lo segnala', () {
      presenter.start();

      expect(presenter.state.phase, TranscriptionPhase.idle);
      expect(presenter.state.cubeNotConnected, isTrue);
    });

    test('la segnalazione arriva anche a chi ascolta i cambiamenti', () async {
      final states = collect(presenter.changes);

      presenter.start();
      await settle();

      expect(states, hasLength(1));
      expect(states.single.cubeNotConnected, isTrue);
    });

    test('la segnalazione sparisce quando la trascrizione parte', () async {
      presenter.start();
      await connectCube();

      presenter.start();
      await settle();
      presenter.finish();
      presenter.reset();
      await settle();

      expect(presenter.state.phase, TranscriptionPhase.idle);
      expect(presenter.state.cubeNotConnected, isFalse);
    });

    test('un secondo avvio a trascrizione in corso è ignorato', () async {
      await connectCube();
      presenter.start();

      presenter.start();

      expect(presenter.state.phase, TranscriptionPhase.recording);
      expect(presenter.state.cubeNotConnected, isFalse);
    });

    test("l'orientamento si sceglie solo a riposo", () async {
      await connectCube();
      presenter.start();

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(presenter.state.orientation, Orientation.standard);
    });
  });

  group('TranscriptionPresenter: fine e riscrittura', () {
    test('finish chiude la trascrizione e tiene le mosse', () async {
      await connectCube();
      presenter.start();
      await emit('R U');

      presenter.finish();
      await settle();

      expect(presenter.state.phase, TranscriptionPhase.finished);
      expect(presenter.state.text, 'R U');
      expect(presenter.state.stoppedByDisconnection, isFalse);
    });

    test('se il cubo si disconnette la trascrizione si chiude', () async {
      await connectCube();
      presenter.start();
      await emit('R U');

      connection.dropConnection();
      await settle();

      expect(presenter.state.phase, TranscriptionPhase.finished);
      expect(presenter.state.stoppedByDisconnection, isTrue);
      expect(presenter.state.text, 'R U');
    });

    test('una riscrittura equivalente cambia il testo', () async {
      await record("D B U B' U' D'");

      final result = presenter.rewrite("Uw R U R' U' Uw'");
      await settle();

      expect(result, RewriteResult.accepted);
      expect(presenter.state.text, "Uw R U R' U' Uw'");
      expect(presenter.state.moveCount, 6);
    });

    test('una riscrittura non equivalente non cambia niente', () async {
      await record('R U');

      final result = presenter.rewrite('R D');
      await settle();

      expect(result, RewriteResult.notEquivalent);
      expect(presenter.state.text, 'R U');
    });

    test('un testo che non è notazione è rifiutato', () async {
      await record('R U');

      final result = presenter.rewrite('R Q');
      await settle();

      expect(result, RewriteResult.invalidNotation);
      expect(presenter.state.text, 'R U');
    });

    test('non si riscrive una trascrizione che non è finita', () async {
      await connectCube();
      presenter.start();
      await emit('R U');

      final result = presenter.rewrite('R U');

      expect(result, RewriteResult.notFinished);
    });
  });

  group('TranscriptionPresenter: nuova trascrizione e uscita', () {
    test('reset torna a riposo, senza mosse e con la stessa scelta', () async {
      await connectCube();
      presenter.chooseOrientation(_yellowTop());
      await settle();
      presenter.start();
      await emit('D L');
      presenter.finish();

      presenter.reset();
      await settle();

      final state = presenter.state;
      expect(state.phase, TranscriptionPhase.idle);
      expect(state.text, '');
      expect(state.moveCount, 0);
      expect(state.orientation, _yellowTop());
    });

    test('reset toglie anche la chiusura per disconnessione', () async {
      await connectCube();
      presenter.start();
      connection.dropConnection();
      await settle();
      expect(presenter.state.stoppedByDisconnection, isTrue);

      presenter.reset();
      await settle();

      expect(presenter.state.stoppedByDisconnection, isFalse);
    });

    test('leave a trascrizione in corso toglie tutto', () async {
      await connectCube();
      presenter.start();
      await emit('R U');

      presenter.leave();
      await settle();

      expect(presenter.state.phase, TranscriptionPhase.idle);
      expect(presenter.state.text, '');
    });

    test('leave toglie anche la segnalazione del cubo non connesso', () async {
      presenter.start();
      expect(presenter.state.cubeNotConnected, isTrue);

      presenter.leave();

      expect(presenter.state.cubeNotConnected, isFalse);
    });

    test('leave a riposo non fa niente', () async {
      final states = collect(presenter.changes);

      presenter.leave();
      await settle();

      expect(presenter.state.phase, TranscriptionPhase.idle);
      expect(states, isEmpty);
    });
  });

  group('TranscriptionPresenter: cambiamenti', () {
    test('ogni passo della trascrizione dà un nuovo stato', () async {
      await connectCube();
      final states = collect(presenter.changes);

      presenter.start();
      await settle();
      await emit('R');
      await emit('U', from: 2000);
      presenter.finish();
      await settle();

      expect(
        [for (final state in states) state.phase],
        [
          TranscriptionPhase.recording,
          TranscriptionPhase.recording,
          TranscriptionPhase.recording,
          TranscriptionPhase.finished,
        ],
      );
      expect([for (final state in states) state.text], ['', 'R', 'R U', 'R U']);
    });

    test('un orientamento nuovo dà uno stato, lo stesso no', () async {
      final states = collect(presenter.changes);

      presenter.chooseOrientation(Orientation.standard);
      await settle();
      expect(states, isEmpty);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(states, hasLength(1));
      expect(states.single.orientation, _yellowTop());
    });

    test('dispose chiude i cambiamenti ma non il servizio', () async {
      await connectCube();
      final closed = expectLater(presenter.changes, emitsDone);

      await presenter.dispose();

      await closed;
      expect(service.start(), isTrue);
      await emit('R');
      expect(service.text, 'R');
    });
  });
}
