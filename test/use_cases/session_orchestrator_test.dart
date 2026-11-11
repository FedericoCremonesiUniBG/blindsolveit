import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/fake_screen_wake_lock.dart';
import '../fixtures/fake_user_data_repository.dart';
import '../fixtures/move_text.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _r = Move(Face.right, Turn.clockwise);
const _u = Move(Face.up, Turn.clockwise);

/// Due stati non risolti e diversi tra loro: dopo R e dopo R U.
CubeState _afterR() => CubeState.solved.apply(_r);
CubeState _afterRU() => CubeState.solved.apply(_r).apply(_u);

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// L'attesa delle mosse in ritardo, nei test, e il tempo da aspettare perché
/// sia finita.
const _lateWait = Duration(milliseconds: 150);
Future<void> _afterWait() =>
    Future<void>.delayed(const Duration(milliseconds: 250));

/// Le fasi in cui c'è un tentativo da portare avanti: quelle in cui un
/// tentativo si può interrompere.
const _activePhases = [
  SessionPhase.needsSolvedConfirmation,
  SessionPhase.needsSolvedCube,
  SessionPhase.scrambleMistake,
  SessionPhase.scramble,
  SessionPhase.memo,
  SessionPhase.execution,
  SessionPhase.ending,
];

/// Un valutatore che dà sempre lo stesso risultato, per provare che
/// l'orchestratore usa quello ricevuto.
class _FixedEvaluator extends AttemptEvaluator {
  const _FixedEvaluator();

  @override
  AttemptResult evaluate(Attempt attempt) => const AttemptResult(
    outcome: Outcome.dnf,
    memoTime: Duration(seconds: 1),
    executionTime: Duration.zero,
    totalTime: Duration(seconds: 1),
  );
}

void main() {
  late FakeCubeConnection connection;
  late FakeScreenWakeLock wakeLock;
  late FakeUserDataRepository repository;
  late ConnectionManager manager;
  late SessionOrchestrator orchestrator;

  // Come l'orientazione scelta dall'utente: il test la cambia e conta quante
  // volte il SessionOrchestrator la legge.
  late Orientation chosenOrientation;
  late int orientationReads;

  // Il servizio che dà lo scramble: il test sceglie quale, quante volte lo si
  // chiede e come risponde.
  late List<Move> scramble;
  late int nowMs;
  late int scrambleCalls;
  Completer<void>? scrambleGate;
  Object? scrambleFailure;

  Future<List<Move>> generateScramble() async {
    scrambleCalls++;
    final gate = scrambleGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = scrambleFailure;
    if (failure != null) {
      throw failure;
    }
    return scramble;
  }

  setUp(() {
    connection = FakeCubeConnection();
    wakeLock = FakeScreenWakeLock();
    repository = FakeUserDataRepository();
    manager = ConnectionManager(connection);
    chosenOrientation = Orientation.standard;
    orientationReads = 0;
    scramble = readMoves("R U' F2");
    nowMs = 0;
    scrambleCalls = 0;
    scrambleGate = null;
    scrambleFailure = null;
    orchestrator = SessionOrchestrator(
      manager,
      MethodConfigService(),
      generateScramble: generateScramble,
      now: () => nowMs,
      screenWakeLock: wakeLock,
      repository: repository,
      lateMovesWait: _lateWait,
      lateMoveTolerance: const Duration(milliseconds: 50),
      readOrientation: () {
        orientationReads++;
        return chosenOrientation;
      },
    );
    addTearDown(manager.dispose);
    addTearDown(orchestrator.dispose);
  });

  /// Connette il cubo finto e, se [known] non è null, ne rende noto lo stato,
  /// come se l'utente avesse confermato quello proposto.
  Future<void> connectCube([CubeState? known]) async {
    await manager.connect(_cube);
    if (known != null) {
      connection.setKnownState(known);
    }
    await settle();
  }

  /// Connette il cubo e avvia il tentativo. Lo stato noto parte da [known].
  Future<void> startWith(CubeState? known) async {
    await connectCube(known);
    expect(orchestrator.startAttempt(), isTrue);
    await settle();
  }

  /// Le mosse di [notation] eseguite sul cubo una dopo l'altra, a 100 ms
  /// l'una dall'altra a partire da [from]. Come fa il connettore, per ogni
  /// mossa prima aggiorna lo stato noto e poi comunica la mossa.
  Future<void> userMoves(String notation, {int from = 1000}) async {
    var timestamp = from;
    for (final move in readMoves(notation)) {
      final current = connection.state;
      if (current is KnownCubeState) {
        connection.setKnownState(current.state.apply(move));
      }
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  /// Porta il tentativo in [SessionPhase.scrambleMistake]: una mossa sbagliata
  /// (`F`) e la sua correzione (`F'`), ma con lo stato noto del cubo diventato
  /// nel frattempo un altro (non risolto), come se una mossa fosse andata
  /// persa o il cubo fosse stato girato a mano. Le correzioni non bastano più
  /// e lo scramble si scarta.
  Future<void> breakScramble() async {
    await startWith(CubeState.solved);
    await userMoves('F');
    connection.setKnownState(_afterR());
    connection.emitMove(TimedMove(readMoves("F'").single, 1100));
    await settle();
  }

  /// Porta il tentativo nella fase [phase], con il cubo connesso e in modo che
  /// ci resti. Per [SessionPhase.ending] il tocco è all'istante 5000; per
  /// [SessionPhase.finished] si aspetta la fine dell'attesa.
  Future<void> reachPhase(SessionPhase phase) async {
    switch (phase) {
      case SessionPhase.idle:
        await connectCube();
      case SessionPhase.needsSolvedConfirmation:
        await startWith(null);
      case SessionPhase.needsSolvedCube:
        await startWith(_afterR());
      case SessionPhase.scrambleMistake:
        await breakScramble();
      case SessionPhase.scramble:
        await startWith(CubeState.solved);
      case SessionPhase.memo:
        await startWith(CubeState.solved);
        await userMoves("R U' F F");
      case SessionPhase.execution:
        await reachPhase(SessionPhase.memo);
        await userMoves('U', from: 2000);
      case SessionPhase.ending:
        await reachPhase(SessionPhase.execution);
        nowMs = 5000;
        expect(orchestrator.finishAttempt(), isTrue);
      case SessionPhase.finished:
        await reachPhase(SessionPhase.ending);
        await _afterWait();
    }
    expect(orchestrator.phase, phase);
  }

  // I tre modi in cui un tentativo può partire e la fase che ne segue.
  final startCases = <(String, CubeState?, SessionPhase)>[
    ('stato sconosciuto', null, SessionPhase.needsSolvedConfirmation),
    ('stato noto non risolto', _afterR(), SessionPhase.needsSolvedCube),
    ('cubo risolto', CubeState.solved, SessionPhase.scramble),
  ];

  group('avvio del tentativo', () {
    test("all'inizio non c'è nessun tentativo", () {
      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.preferences, isNull);
    });

    test('a cubo non connesso il tentativo non parte', () async {
      final changes = collect(orchestrator.phaseChanges);

      expect(orchestrator.startAttempt(), isFalse);
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(changes, isEmpty);
    });

    test('durante la connessione il tentativo non parte', () async {
      final gate = Completer<void>();
      connection.connectGate = gate;
      final connecting = manager.connect(_cube);
      await settle();
      expect(manager.status, isA<Connecting>());

      expect(orchestrator.startAttempt(), isFalse);
      expect(orchestrator.phase, SessionPhase.idle);

      gate.complete();
      await connecting;
    });

    for (final (name, known, expected) in startCases) {
      test('con $name il tentativo parte in ${expected.name}', () async {
        await connectCube(known);

        expect(orchestrator.startAttempt(), isTrue);

        expect(orchestrator.phase, expected);
      });
    }

    // Finché il cubo non è risolto non c'è nessuna preferenza da conservare.
    for (final (name, known, _) in startCases.take(2)) {
      test('con $name non ci sono preferenze', () async {
        await startWith(known);

        expect(orchestrator.preferences, isNull);
      });
    }

    for (final (name, known, _) in startCases) {
      test('con $name il tentativo non si avvia due volte', () async {
        await startWith(known);
        final phase = orchestrator.phase;
        final changes = collect(orchestrator.phaseChanges);

        expect(orchestrator.startAttempt(), isFalse);
        await settle();

        expect(orchestrator.phase, phase);
        expect(changes, isEmpty);
      });
    }
  });

  group('preferenze del tentativo', () {
    test('di default: Old Pochmann, Speffz e orientazione standard', () async {
      await startWith(CubeState.solved);

      final preferences = orchestrator.preferences!;
      expect(preferences.method, same(Method.oldPochmann));
      expect(preferences.scheme, same(LetterScheme.speffz));
      expect(preferences.orientation, Orientation.standard);
    });

    test("sono quelle del servizio e dell'orientazione scelta", () async {
      final otherMethod = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final yellowTop = _yellowTop();
      final custom = SessionOrchestrator(
        manager,
        MethodConfigService(method: otherMethod),
        generateScramble: generateScramble,
        now: () => nowMs,
        screenWakeLock: wakeLock,
        repository: repository,
        readOrientation: () => yellowTop,
      );
      addTearDown(custom.dispose);
      await connectCube(CubeState.solved);

      expect(custom.startAttempt(), isTrue);

      expect(
        custom.preferences,
        AttemptPreferences(
          method: otherMethod,
          scheme: LetterScheme.speffz,
          orientation: yellowTop,
        ),
      );
    });

    test("senza una fonte dell'orientazione vale lo standard", () async {
      final plain = SessionOrchestrator(
        manager,
        MethodConfigService(),
        generateScramble: generateScramble,
        now: () => nowMs,
        screenWakeLock: wakeLock,
        repository: repository,
      );
      addTearDown(plain.dispose);
      await connectCube(CubeState.solved);

      expect(plain.startAttempt(), isTrue);

      expect(plain.preferences!.orientation, Orientation.standard);
    });

    test("si leggono quando il cubo è risolto, non all'avvio", () async {
      await startWith(null);
      expect(orientationReads, 0);

      chosenOrientation = _yellowTop();
      await orchestrator.confirmSolved();
      await settle();

      expect(orientationReads, 1);
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });

    test('si leggono una volta sola per tentativo', () async {
      await startWith(CubeState.solved);
      final first = orchestrator.preferences;
      expect(orientationReads, 1);

      connection.setKnownState(_afterR());
      await settle();
      connection.setKnownState(_afterRU());
      await settle();

      expect(orientationReads, 1);
      expect(orchestrator.preferences, same(first));
    });

    test('un nuovo tentativo le legge di nuovo', () async {
      await startWith(CubeState.solved);
      orchestrator.cancelAttempt();
      chosenOrientation = _yellowTop();

      expect(orchestrator.startAttempt(), isTrue);

      expect(orientationReads, 2);
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });
  });

  group('"Cubo risolto"', () {
    test('da stato sconosciuto imposta lo stato risolto, manda il reset e '
        'passa allo scramble', () async {
      await startWith(null);

      await orchestrator.confirmSolved();
      await settle();

      expect(
        connection.calls,
        containsAllInOrder(['setKnownState', 'resetInternalState']),
      );
      expect(connection.state, const KnownCubeState(CubeState.solved));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("da stato non risolto l'utente può dire che è risolto", () async {
      await startWith(_afterR());

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.state, const KnownCubeState(CubeState.solved));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("un reset fallito non ferma l'avvio", () async {
      await startWith(null);
      connection.resetFailure = const CubeConnectionException('reset fallito');

      await orchestrator.confirmSolved();
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('senza un tentativo da avviare non fa niente', () async {
      await connectCube();
      connection.calls.clear();

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.calls, isEmpty);
      expect(connection.state, const UnknownCubeState());
      expect(orchestrator.phase, SessionPhase.idle);
    });

    test('durante lo scramble è disabilitato', () async {
      await startWith(CubeState.solved);
      expect(orchestrator.phase, SessionPhase.scramble);
      connection.calls.clear();

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.calls, isEmpty);
      expect(orchestrator.phase, SessionPhase.scramble);
    });
  });

  group("il cubo cambia stato durante l'attesa", () {
    test('quando le mosse risolvono il cubo si passa allo scramble', () async {
      await startWith(_afterR());
      final changes = collect(orchestrator.phaseChanges);

      connection.setKnownState(_afterRU());
      await settle();
      expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      expect(changes, isEmpty);

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(changes, [SessionPhase.scramble]);
      expect(orchestrator.preferences, isNotNull);
    });

    test('se lo stato torna sconosciuto serve di nuovo la conferma', () async {
      await startWith(_afterR());

      connection.setStateUnknown();
      await settle();

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });

    test(
      'uno stato sconosciuto che diventa non risolto: serve risolvere',
      () async {
        await startWith(null);

        connection.setKnownState(_afterR());
        await settle();

        expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      },
    );

    test('uno stato sconosciuto che diventa risolto: scramble', () async {
      await startWith(null);

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
    });
  });

  group('durante lo scramble', () {
    test('le mosse del cubo non cambiano la fase né le preferenze', () async {
      await startWith(CubeState.solved);
      final preferences = orchestrator.preferences;
      final changes = collect(orchestrator.phaseChanges);

      connection.setKnownState(_afterR());
      await settle();
      connection.setKnownState(_afterRU());
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(orchestrator.preferences, same(preferences));
      expect(changes, isEmpty);
    });
  });

  group('disconnessione', () {
    for (final (name, known, _) in startCases) {
      test('con $name il tentativo si annulla', () async {
        await startWith(known);
        final changes = collect(orchestrator.phaseChanges);

        connection.dropConnection();
        await settle();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.preferences, isNull);
        expect(changes.last, SessionPhase.idle);
      });
    }

    test('dopo la riconnessione un nuovo tentativo può partire', () async {
      await startWith(CubeState.solved);
      connection.dropConnection();
      await settle();
      expect(orchestrator.startAttempt(), isFalse);

      await manager.connect(_cube);

      expect(orchestrator.startAttempt(), isTrue);
      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });
  });

  group('annullamento', () {
    for (final (name, known, _) in startCases) {
      test('con $name riporta a idle e toglie le preferenze', () async {
        await startWith(known);
        final changes = collect(orchestrator.phaseChanges);

        orchestrator.cancelAttempt();
        await settle();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.preferences, isNull);
        expect(changes, [SessionPhase.idle]);
      });
    }

    test('senza un tentativo non emette niente', () async {
      await connectCube();
      final changes = collect(orchestrator.phaseChanges);

      orchestrator.cancelAttempt();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(changes, isEmpty);
    });

    test('dopo un annullamento il tentativo può ripartire', () async {
      await startWith(null);
      orchestrator.cancelAttempt();

      expect(orchestrator.startAttempt(), isTrue);

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });

    test('dopo un annullamento lo stato del cubo non muove la fase', () async {
      await startWith(null);
      orchestrator.cancelAttempt();

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.preferences, isNull);
    });
  });

  group('fasi comunicate', () {
    test("phaseChanges emette solo i cambiamenti, nell'ordine", () async {
      await connectCube();
      final changes = collect(orchestrator.phaseChanges);

      orchestrator.startAttempt();
      await orchestrator.confirmSolved();
      await settle();
      orchestrator.cancelAttempt();
      await settle();

      expect(changes, [
        SessionPhase.needsSolvedConfirmation,
        SessionPhase.scramble,
        SessionPhase.idle,
      ]);
    });
  });

  group('scramble guidato', () {
    test(
      'entrando nello scramble si chiede lo scramble e compare la guida',
      () async {
        await startWith(CubeState.solved);

        expect(scrambleCalls, 1);
        expect(orchestrator.guide!.moves, scramble);
        expect(orchestrator.guide!.currentIndex, 0);
        expect(orchestrator.memoStartedAt, isNull);
      },
    );

    test("finché lo scramble non è pronto la guida non c'è", () async {
      scrambleGate = Completer<void>();
      await connectCube(CubeState.solved);
      final guides = collect(orchestrator.guideChanges);

      orchestrator.startAttempt();
      await settle();
      expect(orchestrator.phase, SessionPhase.scramble);
      expect(orchestrator.guide, isNull);
      expect(guides, isEmpty);

      scrambleGate!.complete();
      await settle();

      expect(orchestrator.guide!.moves, scramble);
      expect(guides, hasLength(1));
    });

    test(
      'le mosse fatte mentre lo scramble si calcola non si perdono',
      () async {
        scrambleGate = Completer<void>();
        await startWith(CubeState.solved);
        await userMoves('R');
        expect(orchestrator.guide, isNull);

        scrambleGate!.complete();
        await settle();

        expect(orchestrator.guide!.statusOf(0), ScrambleMoveStatus.done);
        expect(orchestrator.guide!.currentIndex, 1);
      },
    );

    test(
      'una mossa sbagliata fatta mentre si calcola dà le correzioni',
      () async {
        scrambleGate = Completer<void>();
        await startWith(CubeState.solved);
        await userMoves('F');

        scrambleGate!.complete();
        await settle();

        expect(orchestrator.phase, SessionPhase.scramble);
        expect(orchestrator.guide!.isOffTrack, isTrue);
        expect(orchestrator.guide!.corrections, readMoves("F'"));
      },
    );

    test(
      'una mossa sbagliata e annullata mentre si calcola non lascia tracce',
      () async {
        scrambleGate = Completer<void>();
        await startWith(CubeState.solved);
        await userMoves("F F'");

        scrambleGate!.complete();
        await settle();

        expect(orchestrator.phase, SessionPhase.scramble);
        expect(orchestrator.guide!.isOffTrack, isFalse);
        expect(orchestrator.guide!.doneCount, 0);
      },
    );

    test('le mosse giuste fanno avanzare la guida e si comunicano', () async {
      await startWith(CubeState.solved);
      final guides = collect(orchestrator.guideChanges);

      await userMoves('R');
      expect(orchestrator.guide!.currentIndex, 1);
      await userMoves("U'", from: 2000);
      expect(orchestrator.guide!.currentIndex, 2);
      await userMoves('F', from: 3000);
      expect(orchestrator.guide!.statusOf(2), ScrambleMoveStatus.partial);

      expect(guides, hasLength(3));
      expect(guides.last, same(orchestrator.guide));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("un mezzo giro si accetta come due quarti antiorari", () async {
      scramble = readMoves('R2 U');
      await startWith(CubeState.solved);

      await userMoves("R' R'");

      expect(orchestrator.guide!.statusOf(0), ScrambleMoveStatus.done);
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('due facce opposte si accettano in qualunque ordine', () async {
      scramble = readMoves("R L' U");
      await startWith(CubeState.solved);

      await userMoves("L' R");

      expect(orchestrator.guide!.currentIndex, 2);
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('a scramble completo la guida è completa e parte la memo', () async {
      await startWith(CubeState.solved);
      final guides = collect(orchestrator.guideChanges);

      await userMoves("R U' F F", from: 5000);

      expect(guides.last.isComplete, isTrue);
      expect(orchestrator.phase, SessionPhase.memo);
      expect(orchestrator.memoStartedAt, 5300);
      expect(orchestrator.executionStartedAt, isNull);
      expect(orchestrator.guide, isNull);
      expect(orchestrator.preferences, isNotNull);
    });

    test(
      "con facce opposte l'istante è quello della mossa che completa",
      () async {
        scramble = readMoves("R L'");
        await startWith(CubeState.solved);

        await userMoves("L' R", from: 7000);

        expect(orchestrator.phase, SessionPhase.memo);
        expect(orchestrator.memoStartedAt, 7100);
      },
    );

    test('una mossa sbagliata dà le correzioni e lo scramble resta', () async {
      await startWith(CubeState.solved);
      final changes = collect(orchestrator.phaseChanges);
      final guides = collect(orchestrator.guideChanges);

      await userMoves('F');

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(changes, isEmpty);
      expect(guides, hasLength(1));
      expect(guides.single.corrections, readMoves("F'"));
      expect(orchestrator.guide!.currentIndex, 0);
      expect(orchestrator.preferences, isNotNull);
      expect(scrambleCalls, 1);
    });

    test('se le correzioni non bastano lo scramble si scarta', () async {
      await startWith(CubeState.solved);
      final changes = collect(orchestrator.phaseChanges);
      await userMoves('F');

      // Eseguita la correzione, lo stato noto è un altro dal punto raggiunto.
      connection.setKnownState(_afterR());
      connection.emitMove(TimedMove(readMoves("F'").single, 1100));
      await settle();

      expect(orchestrator.phase, SessionPhase.scrambleMistake);
      expect(orchestrator.guide, isNull);
      expect(orchestrator.preferences, isNull);
      expect(orchestrator.memoStartedAt, isNull);
      expect(changes, [SessionPhase.scrambleMistake]);
    });

    test('a scramble scartato le mosse non contano più', () async {
      await breakScramble();

      await userMoves('U', from: 2000);

      expect(orchestrator.phase, SessionPhase.scrambleMistake);
      expect(scrambleCalls, 1);
    });

    test(
      'risolto il cubo parte un nuovo scramble senza la mossa che lo risolve',
      () async {
        await breakScramble();
        final changes = collect(orchestrator.phaseChanges);

        await userMoves("R'", from: 2000);

        expect(orchestrator.phase, SessionPhase.scramble);
        expect(changes, [SessionPhase.scramble]);
        expect(scrambleCalls, 2);
        expect(orientationReads, 2);
        expect(orchestrator.guide!.doneCount, 0);
      },
    );

    test(
      'se a correzioni finite il cubo è risolto si ricomincia subito',
      () async {
        scramble = readMoves("R2 L' U F2");
        await startWith(CubeState.solved);
        await userMoves('R');
        await userMoves('F', from: 2000);
        final changes = collect(orchestrator.phaseChanges);

        // Il cubo è risolto a mano: lo stato noto non è quello di R.
        connection.setKnownState(CubeState.solved);
        connection.emitMove(TimedMove(readMoves("F'").single, 2100));
        await settle();

        expect(changes, [SessionPhase.scrambleMistake, SessionPhase.scramble]);
        expect(scrambleCalls, 2);
        expect(orchestrator.guide!.doneCount, 0);
        expect(orchestrator.guide!.statusOf(0), ScrambleMoveStatus.pending);
      },
    );

    test('con lo stato sconosciuto dopo un errore serve la conferma', () async {
      await breakScramble();

      connection.setStateUnknown();
      await settle();
      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
      await orchestrator.confirmSolved();
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(scrambleCalls, 2);
    });

    test(
      '"Cubo risolto" dopo lo scramble scartato ricomincia da capo',
      () async {
        await breakScramble();

        await orchestrator.confirmSolved();
        await settle();

        expect(connection.state, const KnownCubeState(CubeState.solved));
        expect(orchestrator.phase, SessionPhase.scramble);
        expect(scrambleCalls, 2);
      },
    );

    test(
      'la mossa che risolve il cubo non è la prima dello scramble',
      () async {
        // Lo scramble comincia con R e il cubo è risolto dalla R: se la mossa
        // che lo risolve contasse, la guida risulterebbe già avanzata.
        await startWith(CubeState.solved.apply(readMoves("R'").single));
        expect(orchestrator.phase, SessionPhase.needsSolvedCube);

        await userMoves('R');

        expect(orchestrator.phase, SessionPhase.scramble);
        expect(orchestrator.guide!.doneCount, 0);
        expect(orchestrator.guide!.currentIndex, 0);
      },
    );

    test(
      'annullando mentre lo scramble si calcola lo scramble si scarta',
      () async {
        scrambleGate = Completer<void>();
        await startWith(CubeState.solved);
        final guides = collect(orchestrator.guideChanges);

        orchestrator.cancelAttempt();
        scrambleGate!.complete();
        await settle();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.guide, isNull);
        expect(guides, isEmpty);
      },
    );

    test('se lo scramble non si trova il tentativo si annulla', () async {
      scrambleFailure = StateError('nessuno scramble');
      await connectCube(CubeState.solved);
      final changes = collect(orchestrator.phaseChanges);

      orchestrator.startAttempt();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.scrambleError, isA<StateError>());
      expect(orchestrator.guide, isNull);
      expect(changes, [SessionPhase.scramble, SessionPhase.idle]);

      scrambleFailure = null;
      expect(orchestrator.startAttempt(), isTrue);
      expect(orchestrator.scrambleError, isNull);
    });

    test('la disconnessione durante lo scramble toglie la guida', () async {
      await startWith(CubeState.solved);

      connection.dropConnection();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.guide, isNull);
    });

    test('un nuovo tentativo chiede un nuovo scramble', () async {
      await startWith(CubeState.solved);
      orchestrator.cancelAttempt();

      expect(orchestrator.startAttempt(), isTrue);
      await settle();

      expect(scrambleCalls, 2);
      expect(orchestrator.guide!.currentIndex, 0);
    });
  });

  group('correzioni dello scramble', () {
    test('eseguita la correzione la sequenza riprende dal punto', () async {
      await startWith(CubeState.solved);
      await userMoves('R');
      final changes = collect(orchestrator.phaseChanges);

      await userMoves('F', from: 2000);
      expect(orchestrator.guide!.corrections, readMoves("F'"));
      expect(orchestrator.guide!.currentIndex, 1);

      await userMoves("F'", from: 3000);

      expect(orchestrator.guide!.isOffTrack, isFalse);
      expect(orchestrator.guide!.corrections, isEmpty);
      expect(orchestrator.guide!.currentIndex, 1);
      expect(orchestrator.phase, SessionPhase.scramble);
      expect(changes, isEmpty);
      expect(scrambleCalls, 1);
    });

    test('più mosse errate: le correzioni vanno eseguite una a una', () async {
      await startWith(CubeState.solved);

      await userMoves('F L D');
      expect(orchestrator.guide!.corrections, readMoves("D' L' F'"));

      await userMoves("D'", from: 2000);
      expect(orchestrator.guide!.corrections, readMoves("L' F'"));

      await userMoves("L' F'", from: 3000);
      expect(orchestrator.guide!.isOffTrack, isFalse);
      expect(orchestrator.guide!.currentIndex, 0);
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('una mossa che non è la correzione la allunga', () async {
      await startWith(CubeState.solved);
      await userMoves('F');

      await userMoves('U', from: 2000);

      expect(orchestrator.guide!.corrections, readMoves("U' F'"));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('fuori strada la mossa giusta non fa avanzare la guida', () async {
      await startWith(CubeState.solved);
      await userMoves('F');

      await userMoves('R', from: 2000);

      expect(orchestrator.guide!.currentIndex, 0);
      expect(orchestrator.guide!.corrections, readMoves("R' F'"));
    });

    test('la guida si comunica a ogni mossa, anche errata', () async {
      await startWith(CubeState.solved);
      final guides = collect(orchestrator.guideChanges);

      await userMoves("R F F'");

      expect(guides, hasLength(3));
      expect(guides.map((guide) => guide.isOffTrack), [false, true, false]);
      expect(guides.last, same(orchestrator.guide));
    });

    test('un mezzo giro a metà resta tale dopo una correzione', () async {
      scramble = readMoves('R2 U');
      await startWith(CubeState.solved);

      await userMoves("R F F'");
      expect(orchestrator.guide!.statusOf(0), ScrambleMoveStatus.partial);

      await userMoves('R', from: 2000);

      expect(orchestrator.guide!.statusOf(0), ScrambleMoveStatus.done);
      expect(orchestrator.guide!.currentIndex, 1);
    });

    test('dopo le correzioni lo scramble arriva alla memo', () async {
      await startWith(CubeState.solved);

      await userMoves('R');
      await userMoves("F F'", from: 2000);
      await userMoves("U' F F", from: 3000);

      expect(orchestrator.phase, SessionPhase.memo);
      expect(orchestrator.memoStartedAt, 3200);
    });

    test('lo stato sconosciuto durante le correzioni interrompe', () async {
      await startWith(CubeState.solved);
      await userMoves('F');
      final reasons = collect(orchestrator.interruptions);

      connection.setStateUnknown();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.unknownState);
      expect(reasons, [InterruptionReason.unknownState]);
      expect(orchestrator.guide, isNull);
    });

    test('con lo stato sconosciuto a correzioni finite interrompe', () async {
      await startWith(CubeState.solved);
      await userMoves('F');

      connection.setStateUnknown();
      connection.emitMove(TimedMove(readMoves("F'").single, 1100));
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.unknownState);
      expect(orchestrator.guide, isNull);
    });

    test('la disconnessione durante le correzioni interrompe', () async {
      await startWith(CubeState.solved);
      await userMoves('F');

      connection.dropConnection();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.disconnected);
      expect(orchestrator.guide, isNull);
    });
  });

  group('memo, esecuzione e fine', () {
    /// Porta il tentativo in memo: scramble `R U' F2` eseguito a 100 ms una
    /// mossa dall'altra, l'ultima all'istante `from + 300`.
    Future<void> startMemo({int from = 1000}) async {
      await startWith(CubeState.solved);
      await userMoves("R U' F F", from: from);
      expect(orchestrator.phase, SessionPhase.memo);
    }

    /// Porta il tentativo in esecuzione: dopo la memo di [startMemo], una
    /// mossa `U` all'istante 2000.
    Future<void> startExecution() async {
      await startMemo();
      await userMoves('U', from: 2000);
      expect(orchestrator.phase, SessionPhase.execution);
    }

    /// Chiude il tentativo all'istante [tap] e aspetta la fine dell'attesa.
    Future<void> finishAt(int tap) async {
      nowMs = tap;
      expect(orchestrator.finishAttempt(), isTrue);
      await _afterWait();
    }

    test('se lo stato noto non è quello dello scramble: errore', () async {
      await startWith(CubeState.solved);
      await userMoves("R U' F");

      // Lo stato noto cambia in modo imprevisto prima dell'ultima mossa.
      connection.setKnownState(_afterR());
      connection.emitMove(TimedMove(readMoves('F').single, 1300));
      await settle();

      expect(orchestrator.phase, SessionPhase.scrambleMistake);
      expect(orchestrator.memoStartedAt, isNull);
    });

    test('se lo stato noto è sconosciuto alla fine dello scramble', () async {
      await startWith(CubeState.solved);
      await userMoves("R U' F");
      final reasons = collect(orchestrator.interruptions);

      // Lo stato diventa sconosciuto insieme all'ultima mossa dello scramble.
      connection.setStateUnknown();
      connection.emitMove(TimedMove(readMoves('F').single, 1300));
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.unknownState);
      expect(reasons, [InterruptionReason.unknownState]);
      expect(orchestrator.memoStartedAt, isNull);
    });

    test("la prima mossa dopo lo scramble inizia l'esecuzione", () async {
      await startMemo();

      await userMoves('U', from: 2000);

      expect(orchestrator.phase, SessionPhase.execution);
      expect(orchestrator.memoStartedAt, 1300);
      expect(orchestrator.executionStartedAt, 2000);
    });

    test("il tocco in esecuzione comincia l'attesa", () async {
      await startExecution();
      nowMs = 5000;

      expect(orchestrator.finishAttempt(), isTrue);

      expect(orchestrator.phase, SessionPhase.ending);
      expect(orchestrator.attempt, isNull);
    });

    test("finita l'attesa il tentativo è pronto con i suoi tempi", () async {
      await startMemo();
      await userMoves('U R', from: 2000);

      await finishAt(5000);

      expect(orchestrator.phase, SessionPhase.finished);
      final attempt = orchestrator.attempt!;
      expect(attempt, isA<Attempt>());
      expect(attempt.scramble, readMoves("R U' F2"));
      expect(attempt.preferences, orchestrator.preferences);
      expect(attempt.moves, [
        TimedMove(readMoves('U').single, 2000),
        TimedMove(readMoves('R').single, 2100),
      ]);
      expect(attempt.memoStartedAt, 1300);
      expect(attempt.executionStartedAt, 2000);
      expect(attempt.endedAt, 5000);
      expect(attempt.memoTime, const Duration(milliseconds: 700));
      expect(attempt.executionTime, const Duration(milliseconds: 3000));
      expect(attempt.totalTime, const Duration(milliseconds: 3700));
      expect(
        attempt.finalState,
        CubeState.solved.applyAll(readMoves("R U' F2 U R")),
      );
    });

    test('una mossa in ritardo eseguita prima del tocco conta', () async {
      await startExecution();
      nowMs = 5000;
      orchestrator.finishAttempt();

      await userMoves('R', from: 4990);
      await _afterWait();

      expect(orchestrator.attempt!.moves, hasLength(2));
      expect(orchestrator.attempt!.moves.last.timestamp, 4990);
      expect(orchestrator.attempt!.endedAt, 5000);
    });

    test('dopo il tocco conta solo entro la tolleranza di 50 ms', () async {
      await startExecution();
      nowMs = 5000;
      orchestrator.finishAttempt();

      await userMoves('R', from: 5040);
      await userMoves("R'", from: 5060);
      await _afterWait();

      final attempt = orchestrator.attempt!;
      expect(attempt.moves, hasLength(2));
      // Il tocco non precede l'ultima mossa contata.
      expect(attempt.endedAt, 5040);
      // Lo stato del cubo segue anche la mossa esclusa.
      expect(
        connection.state,
        KnownCubeState(CubeState.solved.applyAll(readMoves("R U' F2 U R R'"))),
      );
    });

    test('il tocco in memo chiude un tentativo senza esecuzione', () async {
      await startMemo();

      await finishAt(3000);

      expect(orchestrator.phase, SessionPhase.finished);
      final attempt = orchestrator.attempt!;
      expect(attempt.executionStartedAt, isNull);
      expect(attempt.moves, isEmpty);
      expect(attempt.memoTime, const Duration(milliseconds: 1700));
      expect(attempt.executionTime, Duration.zero);
      expect(attempt.finalState, attempt.scrambledState);
    });

    test('una mossa in ritardo dopo un tocco in memo inizia', () async {
      await startMemo();
      nowMs = 3000;
      orchestrator.finishAttempt();

      await userMoves('U', from: 2990);
      await _afterWait();

      final attempt = orchestrator.attempt!;
      expect(attempt.executionStartedAt, 2990);
      expect(attempt.memoTime, const Duration(milliseconds: 1690));
      expect(attempt.executionTime, const Duration(milliseconds: 10));
    });

    test("il tocco non precede l'inizio della memo", () async {
      await startMemo();

      await finishAt(1200);

      final attempt = orchestrator.attempt!;
      expect(attempt.endedAt, 1300);
      expect(attempt.totalTime, Duration.zero);
    });

    test('senza memo o esecuzione il tocco non fa niente', () async {
      expect(orchestrator.finishAttempt(), isFalse);

      await startWith(_afterR());
      expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      expect(orchestrator.finishAttempt(), isFalse);

      orchestrator.cancelAttempt();
      await connectCube(CubeState.solved);
      expect(orchestrator.startAttempt(), isTrue);
      await settle();
      expect(orchestrator.phase, SessionPhase.scramble);
      expect(orchestrator.finishAttempt(), isFalse);
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("un secondo tocco durante l'attesa o dopo non fa niente", () async {
      await startExecution();
      nowMs = 5000;
      expect(orchestrator.finishAttempt(), isTrue);

      nowMs = 5100;
      expect(orchestrator.finishAttempt(), isFalse);
      await _afterWait();
      expect(orchestrator.finishAttempt(), isFalse);

      expect(orchestrator.attempt!.endedAt, 5000);
    });

    for (final (name, steps) in <(String, int)>[
      ('in memo', 0),
      ('in esecuzione', 1),
      ("durante l'attesa", 2),
    ]) {
      test('la disconnessione $name annulla il tentativo', () async {
        await startMemo();
        if (steps >= 1) {
          await userMoves('U', from: 2000);
        }
        if (steps >= 2) {
          nowMs = 5000;
          orchestrator.finishAttempt();
        }

        connection.dropConnection();
        await settle();
        await _afterWait();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.attempt, isNull);
        expect(orchestrator.preferences, isNull);
        expect(orchestrator.memoStartedAt, isNull);
      });
    }

    test('a tentativo finito la disconnessione non lo toglie', () async {
      await startExecution();
      await finishAt(5000);

      connection.dropConnection();
      await settle();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.attempt, isNotNull);
    });

    test("annullando durante l'attesa il tentativo non si completa", () async {
      await startExecution();
      nowMs = 5000;
      orchestrator.finishAttempt();

      orchestrator.cancelAttempt();
      await _afterWait();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.attempt, isNull);
    });

    test('annullando a tentativo finito il tentativo si toglie', () async {
      await startExecution();
      await finishAt(5000);

      orchestrator.cancelAttempt();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.attempt, isNull);
      expect(orchestrator.preferences, isNull);
    });

    test('a tentativo finito se ne può avviare un altro', () async {
      await startExecution();
      await finishAt(5000);

      expect(orchestrator.startAttempt(), isTrue);

      // Il cubo non è risolto: la fase è quella di un tentativo che parte.
      expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      expect(orchestrator.attempt, isNull);
      expect(orchestrator.memoStartedAt, isNull);
    });

    for (final (name, steps) in <(String, int)>[
      ('in memo', 0),
      ('in esecuzione', 1),
      ("durante l'attesa", 2),
      ('a tentativo finito', 3),
    ]) {
      test('"Cubo risolto" è disabilitato $name', () async {
        await startMemo();
        if (steps >= 1) {
          await userMoves('U', from: 2000);
        }
        if (steps >= 2) {
          nowMs = 5000;
          orchestrator.finishAttempt();
        }
        if (steps >= 3) {
          await _afterWait();
        }
        final phase = orchestrator.phase;
        connection.calls.clear();

        await orchestrator.confirmSolved();
        await settle();

        expect(connection.calls, isEmpty);
        expect(orchestrator.phase, phase);
      });
    }

    test('le fasi si susseguono nel loro ordine', () async {
      await startWith(CubeState.solved);
      final changes = collect(orchestrator.phaseChanges);

      await userMoves("R U' F F");
      await userMoves('U R', from: 2000);
      nowMs = 5000;
      orchestrator.finishAttempt();
      await _afterWait();

      expect(changes, [
        SessionPhase.memo,
        SessionPhase.execution,
        SessionPhase.ending,
        SessionPhase.finished,
      ]);
    });

    test("dopo dispose l'attesa della fine non produce un tentativo", () async {
      await startExecution();
      nowMs = 5000;
      orchestrator.finishAttempt();

      await orchestrator.dispose();
      await _afterWait();

      expect(orchestrator.phase, SessionPhase.ending);
      expect(orchestrator.attempt, isNull);
    });
  });

  group('esito del tentativo', () {
    /// Scramble `R U' F2`, poi le mosse di [moves] dal 2000 a 100 ms l'una
    /// dall'altra e il tocco a 5000.
    Future<void> finishWith(String moves) async {
      await startWith(CubeState.solved);
      await userMoves("R U' F F");
      await userMoves(moves, from: 2000);
      nowMs = 5000;
      expect(orchestrator.finishAttempt(), isTrue);
      await _afterWait();
      expect(orchestrator.phase, SessionPhase.finished);
    }

    test("prima della fine non c'è un esito", () async {
      await startWith(CubeState.solved);
      await userMoves("R U' F F");
      expect(orchestrator.result, isNull);

      await userMoves('U', from: 2000);
      nowMs = 5000;
      orchestrator.finishAttempt();

      expect(orchestrator.phase, SessionPhase.ending);
      expect(orchestrator.result, isNull);
    });

    test('con il cubo risolto è un successo', () async {
      await finishWith("F F U R'");

      final result = orchestrator.result!;
      expect(result.outcome, Outcome.success);
      expect(result.totalTime, const Duration(milliseconds: 3700));
      expect(result.officialTime, const Duration(milliseconds: 3700));
    });

    test('con il cubo a una mossa dal risolto è un +2', () async {
      await finishWith('F F U');

      final result = orchestrator.result!;
      expect(result.outcome, Outcome.plusTwo);
      expect(result.totalTime, const Duration(milliseconds: 3700));
      expect(result.officialTime, const Duration(milliseconds: 5700));
    });

    test('con un altro stato è un DNF', () async {
      await finishWith('U R');

      final result = orchestrator.result!;
      expect(result.outcome, Outcome.dnf);
      expect(result.officialTime, isNull);
    });

    test('un tocco in memo, senza mosse, è un DNF', () async {
      await finishWith('');

      expect(orchestrator.result!.outcome, Outcome.dnf);
      expect(orchestrator.result!.executionTime, Duration.zero);
    });

    test("le mosse dopo il tocco non contano per l'esito", () async {
      await startWith(CubeState.solved);
      await userMoves("R U' F F");
      await userMoves('F F U', from: 2000);
      nowMs = 5000;
      orchestrator.finishAttempt();

      // Dopo il tocco l'utente risolve il cubo: lo stato lo segue, il
      // tentativo no.
      await userMoves("R'", from: 5200);
      await _afterWait();

      expect(connection.state, const KnownCubeState(CubeState.solved));
      expect(orchestrator.result!.outcome, Outcome.plusTwo);
    });

    test("annullando a tentativo finito l'esito si toglie", () async {
      await finishWith("F F U R'");

      orchestrator.cancelAttempt();

      expect(orchestrator.result, isNull);
    });

    test('si usa il valutatore ricevuto', () async {
      final custom = SessionOrchestrator(
        manager,
        MethodConfigService(),
        generateScramble: generateScramble,
        now: () => nowMs,
        screenWakeLock: wakeLock,
        repository: repository,
        lateMovesWait: _lateWait,
        evaluator: const _FixedEvaluator(),
      );
      addTearDown(custom.dispose);
      await connectCube(CubeState.solved);
      expect(custom.startAttempt(), isTrue);
      await settle();
      await userMoves("R U' F F");
      nowMs = 3000;
      custom.finishAttempt();
      await _afterWait();

      expect(custom.phase, SessionPhase.finished);
      expect(custom.result!.outcome, Outcome.dnf);
      expect(custom.result!.totalTime, const Duration(seconds: 1));
    });
  });

  group('salvataggio del tentativo', () {
    test('a fine attesa salva il tentativo con il suo esito', () async {
      await reachPhase(SessionPhase.finished);

      expect(repository.saved, hasLength(1));
      expect(repository.saved.single.attempt, same(orchestrator.attempt));
      expect(repository.saved.single.outcome, orchestrator.result!.outcome);
    });

    test("salva l'esito del valutatore, non quello dello stato", () async {
      final custom = SessionOrchestrator(
        manager,
        MethodConfigService(),
        generateScramble: generateScramble,
        now: () => nowMs,
        screenWakeLock: wakeLock,
        repository: repository,
        lateMovesWait: _lateWait,
        evaluator: const _FixedEvaluator(),
      );
      addTearDown(custom.dispose);
      await connectCube(CubeState.solved);
      expect(custom.startAttempt(), isTrue);
      await settle();
      // Lo scramble `R U' F2` e poi le sue mosse inverse: il cubo torna
      // risolto, l'esito vero sarebbe Successo, ma il valutatore dà DNF.
      await userMoves("R U' F F");
      await userMoves("F2 U R'", from: 2000);
      nowMs = 5000;
      custom.finishAttempt();
      await _afterWait();

      expect(repository.saved.single.outcome, Outcome.dnf);
    });

    test('salva la copia delle preferenze del tentativo', () async {
      chosenOrientation = _yellowTop();

      await reachPhase(SessionPhase.finished);

      expect(
        repository.saved.single.attempt.preferences,
        AttemptPreferences(
          method: Method.oldPochmann,
          scheme: LetterScheme.speffz,
          orientation: _yellowTop(),
        ),
      );
    });

    test("dà l'id del salvataggio e lo toglie con il tentativo", () async {
      await reachPhase(SessionPhase.finished);

      expect(orchestrator.savedAttemptId, 1);
      expect(orchestrator.saveError, isNull);

      orchestrator.cancelAttempt();

      expect(orchestrator.savedAttemptId, isNull);
    });

    test("non salva prima della fine dell'attesa", () async {
      await reachPhase(SessionPhase.ending);

      expect(repository.saveCalls, 0);
      expect(orchestrator.savedAttemptId, isNull);
    });

    test('resta in attesa finché il salvataggio non è finito', () async {
      repository.saveGate = Completer<void>();
      await reachPhase(SessionPhase.ending);
      await _afterWait();

      expect(repository.saveCalls, 1);
      expect(orchestrator.phase, SessionPhase.ending);
      expect(orchestrator.attempt, isNull);
      expect(orchestrator.result, isNull);
      expect(orchestrator.savedAttemptId, isNull);

      repository.saveGate!.complete();
      await settle();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.attempt, isNotNull);
      expect(orchestrator.result, isNotNull);
      expect(orchestrator.savedAttemptId, 1);
    });

    test('se il salvataggio fallisce il tentativo finisce lo stesso', () async {
      final failure = StateError('disco pieno');
      repository.saveFailure = failure;

      await reachPhase(SessionPhase.finished);

      expect(orchestrator.attempt, isNotNull);
      expect(orchestrator.result, isNotNull);
      expect(orchestrator.savedAttemptId, isNull);
      expect(orchestrator.saveError, same(failure));
    });

    test("l'errore di salvataggio si toglie con il tentativo", () async {
      repository.saveFailure = StateError('disco pieno');
      await reachPhase(SessionPhase.finished);

      orchestrator.cancelAttempt();

      expect(orchestrator.saveError, isNull);
    });

    test('annullare mentre si salva scarta il risultato', () async {
      repository.saveGate = Completer<void>();
      await reachPhase(SessionPhase.ending);
      await _afterWait();

      orchestrator.cancelAttempt();
      repository.saveGate!.complete();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.result, isNull);
      expect(orchestrator.savedAttemptId, isNull);
    });

    test('interrompere mentre si salva scarta il risultato', () async {
      repository.saveGate = Completer<void>();
      await reachPhase(SessionPhase.ending);
      await _afterWait();

      expect(
        orchestrator.interruptAttempt(InterruptionReason.leftScreen),
        isTrue,
      );
      repository.saveGate!.complete();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.leftScreen);
      expect(orchestrator.result, isNull);
      expect(orchestrator.savedAttemptId, isNull);
    });

    test("un tentativo interrotto durante l'attesa non si salva", () async {
      await reachPhase(SessionPhase.ending);

      orchestrator.interruptAttempt(InterruptionReason.appInBackground);
      await _afterWait();

      expect(repository.saveCalls, 0);
    });

    test('dispose mentre si salva non dà nessun risultato', () async {
      repository.saveGate = Completer<void>();
      await reachPhase(SessionPhase.ending);
      await _afterWait();

      await orchestrator.dispose();
      repository.saveGate!.complete();
      await settle();

      expect(orchestrator.result, isNull);
      expect(orchestrator.savedAttemptId, isNull);
    });

    test('le mosse arrivate mentre si salva non si contano più', () async {
      repository.saveGate = Completer<void>();
      await reachPhase(SessionPhase.memo);
      nowMs = 5000;
      expect(orchestrator.finishAttempt(), isTrue);
      await _afterWait();

      // Una mossa dentro la tolleranza del tocco, ma arrivata a tentativo già
      // completo e in salvataggio.
      connection.emitMove(TimedMove(_u, 5020));
      await settle();
      repository.saveGate!.complete();
      await settle();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.executionStartedAt, isNull);
      expect(orchestrator.attempt!.executionStartedAt, isNull);
      expect(orchestrator.attempt!.moves, isEmpty);
    });
  });

  group('interruzioni', () {
    test("all'inizio non c'è nessuna interruzione", () async {
      await startWith(CubeState.solved);

      expect(orchestrator.interruption, isNull);
    });

    for (final phase in _activePhases) {
      test('la disconnessione in ${phase.name} interrompe', () async {
        await reachPhase(phase);
        final reasons = collect(orchestrator.interruptions);
        final changes = collect(orchestrator.phaseChanges);

        // Il cubo che si disconnette torna prima sconosciuto e poi non
        // connesso: il motivo è uno solo, la disconnessione.
        connection.dropConnection();
        await settle();
        if (phase == SessionPhase.ending) {
          await _afterWait();
        }

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.interruption, InterruptionReason.disconnected);
        expect(reasons, [InterruptionReason.disconnected]);
        expect(changes.last, SessionPhase.idle);
        expect(orchestrator.attempt, isNull);
        expect(orchestrator.preferences, isNull);
      });
    }

    test('a tentativo finito la disconnessione non interrompe', () async {
      await reachPhase(SessionPhase.finished);
      final reasons = collect(orchestrator.interruptions);

      connection.dropConnection();
      await settle();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.result, isNotNull);
      expect(orchestrator.interruption, isNull);
      expect(reasons, isEmpty);
    });

    for (final phase in [
      SessionPhase.scramble,
      SessionPhase.memo,
      SessionPhase.execution,
      SessionPhase.ending,
    ]) {
      test('lo stato sconosciuto in ${phase.name} interrompe', () async {
        await reachPhase(phase);
        final reasons = collect(orchestrator.interruptions);

        connection.setStateUnknown();
        await settle();
        await _afterWait();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.interruption, InterruptionReason.unknownState);
        expect(reasons, [InterruptionReason.unknownState]);
        expect(orchestrator.attempt, isNull);
        expect(orchestrator.preferences, isNull);
        expect(orchestrator.guide, isNull);
        expect(orchestrator.memoStartedAt, isNull);
      });
    }

    test('lo stato sconosciuto a scramble non pronto interrompe', () async {
      scrambleGate = Completer<void>();
      await startWith(CubeState.solved);
      final guides = collect(orchestrator.guideChanges);

      connection.setStateUnknown();
      await settle();
      scrambleGate!.complete();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, InterruptionReason.unknownState);
      expect(orchestrator.guide, isNull);
      expect(guides, isEmpty);
    });

    for (final phase in [
      SessionPhase.needsSolvedCube,
      SessionPhase.scrambleMistake,
    ]) {
      test('in ${phase.name} lo stato sconosciuto non interrompe', () async {
        await reachPhase(phase);
        final reasons = collect(orchestrator.interruptions);

        connection.setStateUnknown();
        await settle();

        expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
        expect(orchestrator.interruption, isNull);
        expect(reasons, isEmpty);
      });
    }

    test('senza scramble il motivo è scrambleUnavailable', () async {
      scrambleFailure = StateError('nessuno scramble');
      await connectCube(CubeState.solved);
      final reasons = collect(orchestrator.interruptions);

      orchestrator.startAttempt();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      const expected = InterruptionReason.scrambleUnavailable;
      expect(orchestrator.interruption, expected);
      expect(orchestrator.scrambleError, isA<StateError>());
      expect(reasons, [expected]);
    });

    for (final reason in [
      InterruptionReason.leftScreen,
      InterruptionReason.appInBackground,
    ]) {
      for (final phase in _activePhases) {
        test('${reason.name} in ${phase.name} interrompe', () async {
          await reachPhase(phase);
          final reasons = collect(orchestrator.interruptions);
          final changes = collect(orchestrator.phaseChanges);

          expect(orchestrator.interruptAttempt(reason), isTrue);
          await settle();

          expect(orchestrator.phase, SessionPhase.idle);
          expect(orchestrator.interruption, reason);
          expect(reasons, [reason]);
          expect(changes, [SessionPhase.idle]);
          expect(orchestrator.preferences, isNull);
          expect(orchestrator.guide, isNull);
          expect(orchestrator.memoStartedAt, isNull);
          expect(orchestrator.executionStartedAt, isNull);
        });
      }
    }

    test('senza un tentativo interruptAttempt non fa niente', () async {
      await connectCube();
      final reasons = collect(orchestrator.interruptions);
      final changes = collect(orchestrator.phaseChanges);

      final interrupted = orchestrator.interruptAttempt(
        InterruptionReason.leftScreen,
      );
      await settle();

      expect(interrupted, isFalse);
      expect(orchestrator.interruption, isNull);
      expect(reasons, isEmpty);
      expect(changes, isEmpty);
    });

    test('a tentativo finito interruptAttempt non fa niente', () async {
      await reachPhase(SessionPhase.finished);
      final reasons = collect(orchestrator.interruptions);

      final interrupted = orchestrator.interruptAttempt(
        InterruptionReason.appInBackground,
      );
      await settle();

      expect(interrupted, isFalse);
      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.attempt, isNotNull);
      expect(orchestrator.result, isNotNull);
      expect(orchestrator.interruption, isNull);
      expect(reasons, isEmpty);
    });

    test("interrompendo nell'attesa il tentativo non si completa", () async {
      await reachPhase(SessionPhase.ending);

      orchestrator.interruptAttempt(InterruptionReason.leftScreen);
      await _afterWait();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.attempt, isNull);
      expect(orchestrator.result, isNull);
    });

    test("dopo un'interruzione le mosse del cubo non contano", () async {
      await reachPhase(SessionPhase.memo);
      orchestrator.interruptAttempt(InterruptionReason.leftScreen);

      await userMoves('U', from: 2000);

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.executionStartedAt, isNull);
      expect(orchestrator.attempt, isNull);
    });

    test('una seconda interruzione non cambia il motivo della prima', () async {
      await reachPhase(SessionPhase.execution);
      final reasons = collect(orchestrator.interruptions);

      expect(
        orchestrator.interruptAttempt(InterruptionReason.leftScreen),
        isTrue,
      );
      expect(
        orchestrator.interruptAttempt(InterruptionReason.appInBackground),
        isFalse,
      );
      connection.dropConnection();
      await settle();

      expect(orchestrator.interruption, InterruptionReason.leftScreen);
      expect(reasons, [InterruptionReason.leftScreen]);
    });

    test("un nuovo tentativo toglie l'interruzione", () async {
      await reachPhase(SessionPhase.scramble);
      orchestrator.interruptAttempt(InterruptionReason.appInBackground);
      expect(orchestrator.interruption, InterruptionReason.appInBackground);

      expect(orchestrator.startAttempt(), isTrue);

      expect(orchestrator.interruption, isNull);
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("annullare un tentativo in corso non è un'interruzione", () async {
      await reachPhase(SessionPhase.scramble);
      final reasons = collect(orchestrator.interruptions);

      orchestrator.cancelAttempt();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.interruption, isNull);
      expect(reasons, isEmpty);
    });

    test("annullare toglie l'avviso di un'interruzione", () async {
      await reachPhase(SessionPhase.execution);
      orchestrator.interruptAttempt(InterruptionReason.leftScreen);
      expect(orchestrator.interruption, InterruptionReason.leftScreen);

      orchestrator.cancelAttempt();

      expect(orchestrator.interruption, isNull);
    });
  });

  group('schermo acceso', () {
    test("all'inizio lo schermo non è tenuto acceso", () async {
      await connectCube(CubeState.solved);

      expect(wakeLock.calls, isEmpty);
      expect(wakeLock.isOn, isFalse);
    });

    test('se il tentativo non parte lo schermo non cambia', () async {
      expect(orchestrator.startAttempt(), isFalse);
      await settle();

      expect(wakeLock.calls, isEmpty);
    });

    for (final phase in _activePhases) {
      test('in ${phase.name} lo schermo è acceso una volta sola', () async {
        await reachPhase(phase);

        expect(wakeLock.isOn, isTrue);
        expect(wakeLock.calls, ['enable']);
      });
    }

    test('lo schermo resta acceso fino alla fine e poi si spegne', () async {
      await reachPhase(SessionPhase.ending);
      expect(wakeLock.isOn, isTrue);

      await _afterWait();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(wakeLock.isOn, isFalse);
      expect(wakeLock.calls, ['enable', 'disable']);
    });

    for (final phase in _activePhases) {
      test('annullando in ${phase.name} lo schermo si spegne', () async {
        await reachPhase(phase);

        orchestrator.cancelAttempt();

        expect(wakeLock.isOn, isFalse);
        expect(wakeLock.calls, ['enable', 'disable']);
      });
    }

    for (final phase in _activePhases) {
      test('la disconnessione in ${phase.name} spegne lo schermo', () async {
        await reachPhase(phase);

        connection.dropConnection();
        await settle();

        expect(wakeLock.isOn, isFalse);
        expect(wakeLock.calls, ['enable', 'disable']);
      });
    }

    test("un'interruzione spegne lo schermo", () async {
      await reachPhase(SessionPhase.memo);

      orchestrator.interruptAttempt(InterruptionReason.appInBackground);

      expect(wakeLock.isOn, isFalse);
      expect(wakeLock.calls, ['enable', 'disable']);
    });

    test('uno stato che torna sconosciuto spegne lo schermo', () async {
      await reachPhase(SessionPhase.execution);

      connection.setStateUnknown();
      await settle();

      expect(wakeLock.isOn, isFalse);
      expect(wakeLock.calls, ['enable', 'disable']);
    });

    test('se lo scramble non si trova lo schermo si spegne', () async {
      scrambleFailure = StateError('nessuno scramble');
      await connectCube(CubeState.solved);

      orchestrator.startAttempt();
      await settle();

      expect(wakeLock.isOn, isFalse);
      expect(wakeLock.calls, ['enable', 'disable']);
    });

    test('un nuovo tentativo dopo la fine riaccende lo schermo', () async {
      await reachPhase(SessionPhase.finished);

      expect(orchestrator.startAttempt(), isTrue);

      expect(wakeLock.isOn, isTrue);
      expect(wakeLock.calls, ['enable', 'disable', 'enable']);
    });

    test('dispose durante il tentativo spegne lo schermo', () async {
      await reachPhase(SessionPhase.memo);

      await orchestrator.dispose();

      expect(wakeLock.isOn, isFalse);
      expect(wakeLock.calls, ['enable', 'disable']);
    });

    test('dispose senza un tentativo non tocca lo schermo', () async {
      await connectCube(CubeState.solved);

      await orchestrator.dispose();

      expect(wakeLock.calls, isEmpty);
    });

    test('dopo dispose un nuovo tentativo non accende lo schermo', () async {
      await connectCube(CubeState.solved);
      await orchestrator.dispose();

      orchestrator.startAttempt();
      await settle();

      expect(wakeLock.calls, isEmpty);
    });

    test('se lo schermo non si accende il tentativo va avanti', () async {
      wakeLock.enableFailure = StateError('wakelock');
      await reachPhase(SessionPhase.execution);

      nowMs = 5000;
      orchestrator.finishAttempt();
      await _afterWait();

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.result, isNotNull);
    });

    test('se lo schermo non si spegne il tentativo finisce', () async {
      wakeLock.disableFailure = StateError('wakelock');

      await reachPhase(SessionPhase.finished);

      expect(orchestrator.phase, SessionPhase.finished);
      expect(orchestrator.result, isNotNull);
      expect(wakeLock.calls, ['enable', 'disable']);
    });
  });

  group('dispose', () {
    test('chiude il flusso delle fasi', () async {
      await orchestrator.dispose();

      await expectLater(orchestrator.phaseChanges, emitsDone);
    });

    test('chiude il flusso delle interruzioni', () async {
      await orchestrator.dispose();

      await expectLater(orchestrator.interruptions, emitsDone);
    });

    test('dopo dispose interruptAttempt non fa niente', () async {
      await reachPhase(SessionPhase.scramble);
      await orchestrator.dispose();

      final interrupted = orchestrator.interruptAttempt(
        InterruptionReason.leftScreen,
      );

      expect(interrupted, isFalse);
      expect(orchestrator.phase, SessionPhase.scramble);
      expect(orchestrator.interruption, isNull);
    });

    test('durante il calcolo dello scramble non dà errori', () async {
      scrambleGate = Completer<void>();
      await startWith(CubeState.solved);

      await orchestrator.dispose();
      scrambleGate!.complete();
      await settle();

      expect(orchestrator.guide, isNull);
    });

    test('dopo dispose lo stato del cubo non muove più la fase', () async {
      await startWith(null);
      await orchestrator.dispose();

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });
  });
}
