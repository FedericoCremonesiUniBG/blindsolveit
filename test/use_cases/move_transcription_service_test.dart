import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
/// U e D si scambiano, R e L si scambiano, F e B restano.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late MoveTranscriptionService service;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    service = MoveTranscriptionService(manager);
    addTearDown(manager.dispose);
    addTearDown(service.dispose);
  });

  Future<void> connectCube() async {
    await manager.connect(_cube);
    await settle();
  }

  /// Le mosse di [notation] eseguite sul cubo, una dopo l'altra. Come il cubo,
  /// le comunica a quarti di giro: un mezzo giro arriva come due mosse uguali.
  Future<void> emit(String notation, {int from = 1000}) async {
    var timestamp = from;
    for (final move in quarterTurns(readMoves(notation))) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  /// Connette il cubo, avvia la trascrizione, esegue [notation] sul cubo e
  /// chiude la trascrizione.
  Future<void> record(String notation) async {
    await connectCube();
    expect(service.start(), isTrue);
    await emit(notation);
    service.finish();
  }

  group('MoveTranscriptionService: ciclo', () {
    test("all'inizio è a riposo e vuota", () {
      expect(service.phase, TranscriptionPhase.idle);
      expect(service.text, '');
      expect(service.moves, isEmpty);
      expect(service.cubeMoves, isEmpty);
      expect(service.orientation, Orientation.standard);
      expect(service.isRewritten, isFalse);
      expect(service.stoppedByDisconnection, isFalse);
    });

    test('start non parte se il cubo non è connesso', () {
      expect(service.start(), isFalse);

      expect(service.phase, TranscriptionPhase.idle);
    });

    test('start parte a cubo connesso', () async {
      await connectCube();

      expect(service.start(), isTrue);

      expect(service.phase, TranscriptionPhase.recording);
    });

    test('le mosse che arrivano prima di start si ignorano', () async {
      await connectCube();
      await emit('R');

      service.start();
      await emit('U');

      expect(service.text, 'U');
      expect(service.cubeMoves, readMoves('U'));
    });

    test('start non riparte da una trascrizione in corso o finita', () async {
      await connectCube();
      expect(service.start(), isTrue);

      expect(service.start(), isFalse);
      service.finish();
      expect(service.start(), isFalse);

      expect(service.phase, TranscriptionPhase.finished);
    });

    test('le mosse si scrivono man mano che arrivano', () async {
      await connectCube();
      service.start();

      await emit('R');
      expect(service.text, 'R');
      await emit('U');
      expect(service.text, 'R U');
      await emit("R'");
      expect(service.text, "R U R'");
      expect(service.moves, WrittenMove.parseAll("R U R'"));
    });

    test('finish chiude: le mosse seguenti si ignorano', () async {
      await record('R U');

      await emit("R'");

      expect(service.phase, TranscriptionPhase.finished);
      expect(service.text, 'R U');
      expect(service.cubeMoves, readMoves('R U'));
    });

    test('finish senza una trascrizione in corso non fa niente', () async {
      final changes = collect(service.changes);

      service.finish();
      await settle();

      expect(service.phase, TranscriptionPhase.idle);
      expect(changes, isEmpty);
    });

    test(
      'cubeMoves dà i quarti di giro come li ha comunicati il cubo',
      () async {
        await record('R2 U');

        expect(service.cubeMoves, readMoves('R R U'));
        expect(service.text, 'R2 U');
      },
    );

    test(
      "reset toglie tutto e torna a riposo, con l'orientamento scelto",
      () async {
        service.chooseOrientation(_yellowTop());
        await record("D L D' L'");

        service.reset();

        expect(service.phase, TranscriptionPhase.idle);
        expect(service.text, '');
        expect(service.cubeMoves, isEmpty);
        expect(service.orientation, _yellowTop());
        expect(service.start(), isTrue);
      },
    );

    test('reset a riposo non fa niente', () async {
      final changes = collect(service.changes);

      service.reset();
      await settle();

      expect(changes, isEmpty);
    });

    test(
      'una disconnessione chiude la trascrizione e ne tiene le mosse',
      () async {
        await connectCube();
        service.start();
        await emit('R U');

        connection.dropConnection();
        await settle();

        expect(service.phase, TranscriptionPhase.finished);
        expect(service.stoppedByDisconnection, isTrue);
        expect(service.text, 'R U');
      },
    );

    test('dopo una disconnessione, reset toglie anche il motivo', () async {
      await connectCube();
      service.start();
      connection.dropConnection();
      await settle();

      service.reset();

      expect(service.stoppedByDisconnection, isFalse);
      expect(service.phase, TranscriptionPhase.idle);
    });

    test(
      'una disconnessione a riposo o a trascrizione finita non conta',
      () async {
        await connectCube();
        connection.dropConnection();
        await settle();
        expect(service.phase, TranscriptionPhase.idle);
        expect(service.stoppedByDisconnection, isFalse);

        await connectCube();
        service.start();
        service.finish();
        connection.dropConnection();
        await settle();

        expect(service.phase, TranscriptionPhase.finished);
        expect(service.stoppedByDisconnection, isFalse);
      },
    );

    test('changes avvisa a ogni cambiamento', () async {
      final changes = collect(service.changes);
      await connectCube();

      service.chooseOrientation(_yellowTop());
      service.start();
      await emit('R');
      await emit('U');
      service.finish();
      service.reset();
      await settle();

      expect(changes, hasLength(6));
    });

    test('dopo dispose le mosse non arrivano più', () async {
      await connectCube();
      service.start();
      await service.dispose();

      await emit('R');

      expect(service.text, '');
    });
  });

  group('MoveTranscriptionService: orientamento', () {
    test("all'inizio è lo standard, e un altro si può dare alla creazione", () {
      final other = MoveTranscriptionService(
        manager,
        initialOrientation: _yellowTop(),
      );
      addTearDown(other.dispose);

      expect(service.orientation, Orientation.standard);
      expect(other.orientation, _yellowTop());
    });

    test('a riposo si può cambiare', () {
      expect(service.chooseOrientation(_yellowTop()), isTrue);

      expect(service.orientation, _yellowTop());
    });

    test("scegliere quello che c'è già non avvisa nessuno", () async {
      final changes = collect(service.changes);

      expect(service.chooseOrientation(Orientation.standard), isTrue);
      await settle();

      expect(changes, isEmpty);
    });

    test('dopo start non si cambia più', () async {
      await connectCube();
      service.start();

      expect(service.chooseOrientation(_yellowTop()), isFalse);

      expect(service.orientation, Orientation.standard);
    });

    test(
      "con il giallo in alto le mosse si scrivono con i nomi dell'utente",
      () async {
        service.chooseOrientation(_yellowTop());

        await record("D L D' L'");

        // L'utente vede in alto la faccia del cubo D e a destra la L.
        expect(service.text, "U R U' R'");
      },
    );

    test('la faccia davanti e quella dietro non cambiano', () async {
      service.chooseOrientation(_yellowTop());

      await record("F B' F2");

      expect(service.text, "F B' F2");
    });
  });

  group('MoveTranscriptionService: fusione delle mosse', () {
    // Le mosse che il cubo comunica, e la trascrizione attesa con il cubo
    // tenuto nello standard. I quarti di giro si sommano modulo 4.
    const cases = <(String, String)>[
      ('', ''),
      ('R', 'R'),
      ("R'", "R'"),
      ('R R', 'R2'),
      ("R' R'", 'R2'),
      ('R R R', "R'"),
      ("R' R' R'", 'R'),
      ('R R R R', ''),
      ("R R'", ''),
      ("R' R", ''),
      ('R2 R', "R'"),
      ('R2 R2', ''),
      ("U R R' U", 'U2'),
      ("U R R' U'", ''),
      ("R U R' U'", "R U R' U'"),
      ('R U U R', 'R U2 R'),
      ('R L R', 'R L R'),
      ("R L' L R", 'R2'),
      ("R U2 U2 R'", ''),
    ];

    for (final (input, expected) in cases) {
      test('"$input" si scrive "$expected"', () {
        final written = MoveTranscriptionService.transcribe(
          readMoves(input),
          Orientation.standard,
        );

        expect(written.join(' '), expected);
      });
    }

    test('la fusione vale anche in diretta, mossa per mossa', () async {
      await connectCube();
      service.start();

      await emit('R');
      expect(service.text, 'R');
      await emit('R');
      expect(service.text, 'R2');
      await emit('R');
      expect(service.text, "R'");
      await emit('R');
      expect(service.text, '');
    });

    test('lo strato centrale arriva come due mosse di facce opposte', () async {
      await record("R L'");

      expect(service.text, "R L'");
    });

    test('la trascrizione fa sul cubo ciò che hanno fatto le mosse', () {
      // Per ogni orientamento e per sequenze a caso (con molte facce
      // ripetute, perché la fusione abbia da fare, comprese facce opposte),
      // lo stato ottenuto dalla trascrizione è quello ottenuto dalle mosse
      // del cubo, e nessuna faccia compare due volte di fila.
      final random = Random(74);
      for (final orientation in Orientation.all) {
        for (var run = 0; run < 30; run++) {
          final length = random.nextInt(15);
          final raw = [
            for (var i = 0; i < length; i++)
              Move(
                Face.values[random.nextInt(4)],
                Turn.values[random.nextInt(Turn.values.length)],
              ),
          ];

          final merged = MoveTranscriptionService.transcribe(raw, orientation);

          final expected = CubeState.solved.applyAll(raw);
          final actual = CubeState.solved.applyAll([
            for (final move in merged) orientation.cubeMoveFor(move),
          ]);
          expect(actual, expected, reason: '$orientation $raw');
          for (var i = 1; i < merged.length; i++) {
            expect(merged[i].face, isNot(merged[i - 1].face));
          }
        }
      }
    });
  });

  group('MoveTranscriptionService: riscrittura', () {
    test('prima della fine non si riscrive', () async {
      expect(service.rewrite('R'), RewriteResult.notFinished);

      await connectCube();
      service.start();

      expect(service.rewrite('R'), RewriteResult.notFinished);
    });

    test('con le mosse wide, se sul cubo sono le stesse', () async {
      await record("D B U B' U' D'");

      final result = service.rewrite("Uw R U R' U' Uw'");

      expect(result, RewriteResult.accepted);
      expect(service.text, "Uw R U R' U' Uw'");
      expect(service.isRewritten, isTrue);
      expect(service.moves.first, const WideMove(Face.up, Turn.clockwise));
      expect(service.cubeMoves, readMoves("D B U B' U' D'"));
    });

    test('con le stesse mosse di faccia', () async {
      await record("D B U B' U' D'");

      expect(service.rewrite("D B U B' U' D'"), RewriteResult.accepted);
    });

    test(
      'una scrittura che sul cubo non fa le stesse mosse si rifiuta',
      () async {
        await record("D B U B' U' D'");

        final result = service.rewrite("R U R' U'");

        expect(result, RewriteResult.notEquivalent);
        expect(service.text, "D B U B' U' D'");
        expect(service.isRewritten, isFalse);
      },
    );

    test('una wide al posto della faccia sbagliata si rifiuta', () async {
      await record("D B U B' U' D'");

      expect(service.rewrite("Dw R U R' U' Dw'"), RewriteResult.notEquivalent);
    });

    test('una notazione non valida si rifiuta', () async {
      await record("D B U B' U' D'");

      final result = service.rewrite('D Q');

      expect(result, RewriteResult.invalidNotation);
      expect(service.text, "D B U B' U' D'");
      expect(service.isRewritten, isFalse);
    });

    test('un mezzo giro si scrive R2 o R R, ma non R', () async {
      await record('R R');
      expect(service.text, 'R2');

      expect(service.rewrite("R' R'"), RewriteResult.accepted);
      expect(service.rewrite('R'), RewriteResult.notEquivalent);
      expect(service.rewrite("R R'"), RewriteResult.notEquivalent);
      expect(service.rewrite('R2'), RewriteResult.accepted);
    });

    test("lo strato centrale: M è R L', in qualunque ordine", () async {
      await record("R L'");
      expect(service.rewrite('M'), RewriteResult.accepted);
      expect(service.rewrite("M'"), RewriteResult.notEquivalent);
    });

    test('lo strato centrale con le mosse in ordine contrario', () async {
      await record("L' R");

      expect(service.text, "L' R");
      expect(service.rewrite('M'), RewriteResult.accepted);
    });

    test('M2 arriva come quattro quarti di giro', () async {
      await record('R R L L');

      expect(service.text, 'R2 L2');
      expect(service.rewrite('M2'), RewriteResult.accepted);
      expect(service.rewrite('M'), RewriteResult.notEquivalent);
    });

    test('una rotazione in più non cambia le mosse del cubo', () async {
      await record('R U');

      expect(service.rewrite('R U y'), RewriteResult.accepted);
      expect(service.text, 'R U y');
    });

    test("si riscrive con l'orientamento scelto", () async {
      service.chooseOrientation(_yellowTop());
      await record("D L D' L'");
      expect(service.text, "U R U' R'");

      expect(service.rewrite("D L D' L'"), RewriteResult.notEquivalent);
      expect(service.rewrite("U R U' R'"), RewriteResult.accepted);
    });

    test('si può riscrivere più volte', () async {
      await record("D B U B' U' D'");

      expect(service.rewrite("Uw R U R' U' Uw'"), RewriteResult.accepted);
      expect(service.rewrite("D B U B' U' D'"), RewriteResult.accepted);

      expect(service.text, "D B U B' U' D'");
    });

    test(
      'una trascrizione vuota si riscrive solo con mosse che si annullano',
      () async {
        await connectCube();
        service.start();
        service.finish();

        expect(service.rewrite("R R'"), RewriteResult.accepted);
        expect(service.rewrite('R'), RewriteResult.notEquivalent);
      },
    );

    test('reset toglie la riscrittura', () async {
      await record("D B U B' U' D'");
      service.rewrite("Uw R U R' U' Uw'");

      service.reset();

      expect(service.isRewritten, isFalse);
      expect(service.text, '');
    });

    test('solo una riscrittura accettata avvisa', () async {
      await record("D B U B' U' D'");
      final changes = collect(service.changes);

      service.rewrite('D Q');
      service.rewrite("R U R' U'");
      service.rewrite("Uw R U R' U' Uw'");
      await settle();

      expect(changes, hasLength(1));
    });
  });
}
