import 'dart:math';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Genera solve di Old Pochmann con un errore iniettato, per verificare che
/// l'analisi ritrovi la causa giusta.
///
/// Parte da una solve corretta, quella che [SolutionPlanner] pianifica per uno
/// scramble, e la altera secondo uno [InjectionScenario]: un'iniezione per ogni
/// modo di sbagliare delle sette cause dei requisiti. Le mosse sono quelle che
/// comunicherebbe il cubo, quarti di giro soltanto: ogni mezzo giro è due
/// quarti uguali, in un verso scelto a caso per ogni solve.
///
/// Un'alterazione si accetta solo se il cubo finisce con un DNF: se lascia il
/// cubo risolto (per esempio una lettera sostituita da un'altra memo valida)
/// o a una mossa dal risolto (+2), lo scenario non è applicabile a
/// quello scramble e si prova con un altro.
///
/// Gli errori di esecuzione si mettono sempre dentro l'algoritmo, lontano
/// dalle sue estremità, e quelli del setup in una delle sue mosse o del suo
/// annullamento: agli estremi del blocco una mossa in più o in meno si
/// confonderebbe con i blocchi vicini.
///
/// È uno strumento di valutazione: non serve all'app.
final class ErrorInjector {
  /// Crea un iniettore. Senza [planner] usa lo schema Speffz con il cubo
  /// tenuto nell'orientazione standard. I numeri a caso (lo scramble, i punti
  /// delle alterazioni) vengono da [random]: con un seme fisso le solve sono
  /// sempre le stesse. [scrambleLength] è il numero di mosse degli scramble
  /// che l'iniettore sceglie da sé.
  ErrorInjector({
    SolutionPlanner? planner,
    Random? random,
    this.scrambleLength = 25,
  }) : planner =
           planner ??
           SolutionPlanner(
             scheme: LetterScheme.speffz,
             orientation: Orientation.standard,
           ),
       _random = random ?? Random();

  /// Il pianificatore che dà la solve corretta e i blocchi delle lettere.
  final SolutionPlanner planner;

  /// Quante mosse ha lo scramble scelto a caso.
  final int scrambleLength;

  final Random _random;

  /// Quanti scramble si provano al massimo prima di dire che uno scenario non
  /// si riesce a iniettare.
  static const _maxTries = 200;

  /// Le mosse dell'algoritmo sotto le quali non c'è un tratto interno dove
  /// mettere un errore.
  static const _minAlgorithmLength = 6;

  /// Le preferenze con cui l'analisi deve leggere le solve generate: Old
  /// Pochmann con lo schema e l'orientazione del [planner].
  AttemptPreferences get preferences => AttemptPreferences(
    method: Method.oldPochmann,
    scheme: planner.scheme,
    orientation: planner.orientation,
  );

  /// Le mosse della solve corretta di [scramble], in quarti di giro con i
  /// mezzi giri nel verso [half].
  List<Move> cleanSolve(Iterable<Move> scramble, {Turn half = Turn.clockwise}) {
    final state = CubeState.solved.applyAll(scramble);
    return _planFor(state, half).moves;
  }

  /// Una solve con l'errore dello [scenario], su uno scramble scelto a caso.
  ///
  /// Lancia [StateError] se dopo molti scramble lo scenario non si è potuto
  /// iniettare.
  InjectedSolve inject(InjectionScenario scenario) {
    for (var tries = 0; tries < _maxTries; tries++) {
      final solve = injectInto(_randomScramble(), scenario);
      if (solve != null) {
        return solve;
      }
    }
    throw StateError(
      'Nessuno scramble adatto allo scenario ${scenario.name} '
      'in $_maxTries prove',
    );
  }

  /// Una solve di [scramble] con l'errore dello [scenario], o null se lo
  /// scenario non si può applicare a questo scramble: manca la cosa da
  /// alterare (la parità da dimenticare, un ciclo di più lettere) oppure il
  /// cubo non finisce con un DNF.
  InjectedSolve? injectInto(
    Iterable<Move> scramble,
    InjectionScenario scenario,
  ) {
    final moves = List<Move>.of(scramble);
    final state = CubeState.solved.applyAll(moves);
    final half = _random.nextBool() ? Turn.clockwise : Turn.counterclockwise;
    final plan = _planFor(state, half);
    final draft = switch (scenario) {
      InjectionScenario.memoWrongLetter => _replaced(
        plan,
        _anyOther,
        (letter, other) => 'la lettera $letter è memorizzata come $other',
      ),
      InjectionScenario.recallSimilarLetter => _replaced(
        plan,
        _neighbour,
        (letter, other) => 'la lettera $letter è richiamata come $other',
      ),
      InjectionScenario.wrongSetupLetter => _replaced(
        plan,
        _withSimilarSetup,
        (letter, other) => 'la lettera $letter ha il setup di $other',
      ),
      InjectionScenario.recallLostLetter => _lostLetter(plan),
      InjectionScenario.forgottenCycle => _forgottenCycle(plan),
      InjectionScenario.parityForgotten => _forgottenParity(plan),
      InjectionScenario.parityUnneeded => _unneededParity(plan),
      InjectionScenario.parityMisplaced => _misplacedParity(plan),
      InjectionScenario.setupWrongMove => _damaged(
        plan,
        _Damage.wrong,
        inSetup: true,
      ),
      InjectionScenario.setupMissingMove => _damaged(
        plan,
        _Damage.missing,
        inSetup: true,
      ),
      InjectionScenario.setupExtraMove => _damaged(
        plan,
        _Damage.extra,
        inSetup: true,
      ),
      InjectionScenario.algorithmWrongMove => _damaged(
        plan,
        _Damage.wrong,
        inSetup: false,
      ),
      InjectionScenario.algorithmMissingMove => _damaged(
        plan,
        _Damage.missing,
        inSetup: false,
      ),
      InjectionScenario.algorithmExtraMove => _damaged(
        plan,
        _Damage.extra,
        inSetup: false,
      ),
    };
    if (draft == null) {
      return null;
    }
    final solved = [for (final block in draft.blocks) ...block.moves];
    if (Outcome.fromState(state.applyAll(solved)) != Outcome.dnf) {
      return null;
    }
    return InjectedSolve(
      scenario: scenario,
      scramble: moves,
      moves: solved,
      kind: draft.kind,
      firstMove: _lengthOf(draft.blocks.take(draft.from)),
      endMove: _lengthOf(draft.blocks.take(draft.to)),
      description: draft.description,
      letter: draft.letter,
      other: draft.other,
    );
  }

  /// Uno scramble di [scrambleLength] mosse a caso, senza due mosse di fila
  /// sulla stessa faccia.
  List<Move> _randomScramble() {
    final moves = <Move>[];
    Face? last;
    while (moves.length < scrambleLength) {
      final face = Face.values[_random.nextInt(Face.values.length)];
      if (face == last) {
        continue;
      }
      moves.add(Move(face, Turn.values[_random.nextInt(Turn.values.length)]));
      last = face;
    }
    return moves;
  }

  /// La solve corretta di [state], blocco per blocco.
  _Plan _planFor(CubeState state, Turn half) {
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);
    final hasParity = planner.needsParity(state);
    return _Plan(
      edgeMemo: edgeMemo,
      cornerMemo: cornerMemo,
      edgeTrace: planner.edgeTrace(state),
      cornerTrace: planner.cornerTrace(state),
      hasParity: hasParity,
      half: half,
      blocks: [
        for (final letter in edgeMemo) _blockFor(BlockKind.edge, letter, half),
        if (hasParity) _parityBlock(half),
        for (final letter in cornerMemo)
          _blockFor(BlockKind.corner, letter, half),
      ],
    );
  }

  /// Il blocco della [letter] di [kind], diviso in setup, algoritmo e
  /// annullamento del setup, con i mezzi giri nel verso [half].
  _Block _blockFor(BlockKind kind, String letter, Turn half) {
    final isEdge = kind == BlockKind.edge;
    final sequence = isEdge
        ? planner.edgeSequence(letter)
        : planner.cornerSequence(letter);
    final setup = _setupOf(kind, letter)!;
    final cube = sequence.cubeMoves;
    final count = setup
        .toMoveSequence(start: planner.orientation)
        .cubeMoves
        .length;
    return _Block(
      kind: kind,
      letter: letter,
      setup: _quarterTurns(cube.sublist(0, count), half),
      algorithm: _quarterTurns(cube.sublist(count, cube.length - count), half),
      undo: _quarterTurns(cube.sublist(cube.length - count), half),
    );
  }

  /// Il blocco dell'algoritmo di parità, senza setup.
  _Block _parityBlock(Turn half) => _Block(
    kind: BlockKind.parity,
    letter: null,
    setup: const [],
    algorithm: _quarterTurns(planner.paritySequences().first.cubeMoves, half),
    undo: const [],
  );

  /// Il setup della [letter] di [kind], o null per le lettere del buffer.
  SetupAlgorithm? _setupOf(BlockKind kind, String letter) =>
      kind == BlockKind.edge
      ? planner.setupMoves.edgeSetup(letter)
      : planner.setupMoves.cornerSetup(letter);

  /// Le lettere di [kind] che hanno un blocco, nell'ordine dello schema.
  List<String> _lettersOf(BlockKind kind) => [
    for (final letter in planner.scheme.letters)
      if (_setupOf(kind, letter) != null) letter,
  ];

  /// Il tipo di pezzi dell'errore, scelto a caso tra quelli che hanno lettere
  /// da eseguire, o null se la solve non ne ha.
  BlockKind? _pickKind(_Plan plan) {
    final kinds = [
      for (final kind in [BlockKind.edge, BlockKind.corner])
        if (plan.memoOf(kind).isNotEmpty) kind,
    ];
    return kinds.isEmpty ? null : kinds[_random.nextInt(kinds.length)];
  }

  /// Una lettera di [kind] diversa da [letter], a caso.
  String? _anyOther(BlockKind kind, String letter) {
    final options = [
      for (final candidate in _lettersOf(kind))
        if (candidate != letter) candidate,
    ];
    return options.isEmpty ? null : options[_random.nextInt(options.length)];
  }

  /// La lettera che segue o precede [letter] nell'alfabeto dello schema, tra
  /// quelle di [kind] (si salta il buffer).
  String? _neighbour(BlockKind kind, String letter) {
    final letters = planner.scheme.letters;
    final options = _lettersOf(kind);
    final step = _random.nextBool() ? 1 : -1;
    var index = letters.indexOf(letter);
    for (var i = 0; i < letters.length; i++) {
      index = (index + step + letters.length) % letters.length;
      if (letters[index] != letter && options.contains(letters[index])) {
        return letters[index];
      }
    }
    return null;
  }

  /// Una lettera di [kind] il cui setup comincia con la stessa mossa di quello
  /// di [letter], a caso; senza, una lettera qualsiasi.
  String? _withSimilarSetup(BlockKind kind, String letter) {
    final first = _setupOf(kind, letter)?.moves.firstOrNull;
    final options = [
      for (final candidate in _lettersOf(kind))
        if (candidate != letter &&
            first != null &&
            _setupOf(kind, candidate)?.moves.firstOrNull == first)
          candidate,
    ];
    return options.isEmpty
        ? _anyOther(kind, letter)
        : options[_random.nextInt(options.length)];
  }

  /// Una lettera della memo sostituita da quella che sceglie [choose], con il
  /// suo blocco intero. [say] racconta la sostituzione.
  _Draft? _replaced(
    _Plan plan,
    String? Function(BlockKind kind, String letter) choose,
    String Function(String letter, String other) say,
  ) {
    final kind = _pickKind(plan);
    if (kind == null) {
      return null;
    }
    final memo = plan.memoOf(kind);
    final index = _random.nextInt(memo.length);
    final letter = memo[index];
    final other = choose(kind, letter);
    if (other == null) {
      return null;
    }
    final position = plan.offsetOf(kind) + index;
    final blocks = [...plan.blocks];
    blocks[position] = _blockFor(kind, other, plan.half);
    return _Draft(
      blocks: blocks,
      kind: kind,
      from: position,
      to: position + 1,
      letter: letter,
      other: other,
      description: '${_name(kind)}: ${say(letter, other)}',
    );
  }

  /// Una lettera in mezzo a un ciclo di almeno due lettere che non si esegue.
  _Draft? _lostLetter(_Plan plan) {
    final kind = _pickKind(plan);
    if (kind == null) {
      return null;
    }
    final cycles = [
      for (final cycle in plan.cyclesOf(kind))
        if (cycle.$2 - cycle.$1 >= 2) cycle,
    ];
    if (cycles.isEmpty) {
      return null;
    }
    final cycle = cycles[_random.nextInt(cycles.length)];
    final index = cycle.$1 + _random.nextInt(cycle.$2 - cycle.$1);
    final position = plan.offsetOf(kind) + index;
    final letter = plan.memoOf(kind)[index];
    final blocks = [...plan.blocks]..removeAt(position);
    return _Draft(
      blocks: blocks,
      kind: kind,
      from: position,
      to: position,
      letter: letter,
      description: '${_name(kind)}: la lettera $letter non è eseguita',
    );
  }

  /// Un ciclo intero della memo che manca.
  _Draft? _forgottenCycle(_Plan plan) {
    final kind = _pickKind(plan);
    if (kind == null) {
      return null;
    }
    final cycles = plan.cyclesOf(kind);
    final cycle = cycles[_random.nextInt(cycles.length)];
    final offset = plan.offsetOf(kind);
    final letters = plan.memoOf(kind).sublist(cycle.$1, cycle.$2);
    final blocks = [
      for (var i = 0; i < plan.blocks.length; i++)
        if (i < offset + cycle.$1 || i >= offset + cycle.$2) plan.blocks[i],
    ];
    return _Draft(
      blocks: blocks,
      kind: kind,
      from: offset + cycle.$1,
      to: offset + cycle.$1,
      letter: letters.first,
      description: '${_name(kind)}: il ciclo ${letters.join(' ')} manca',
    );
  }

  /// La parità che serve e non si esegue.
  _Draft? _forgottenParity(_Plan plan) {
    if (!plan.hasParity) {
      return null;
    }
    final position = plan.edgeMemo.length;
    final blocks = [...plan.blocks]..removeAt(position);
    return _Draft(
      blocks: blocks,
      kind: BlockKind.parity,
      from: position,
      to: position,
      description: "Parità: l'algoritmo serve e non è eseguito",
    );
  }

  /// La parità che non serve e si esegue, dopo gli spigoli.
  _Draft? _unneededParity(_Plan plan) {
    if (plan.hasParity) {
      return null;
    }
    final position = plan.edgeMemo.length;
    final blocks = [...plan.blocks]..insert(position, _parityBlock(plan.half));
    return _Draft(
      blocks: blocks,
      kind: BlockKind.parity,
      from: position,
      to: position + 1,
      description: "Parità: l'algoritmo è eseguito e non serve",
    );
  }

  /// La parità che serve ed è eseguita nel posto sbagliato: il suo blocco si
  /// sposta in un posto a caso tra i blocchi delle lettere, tranne quello
  /// giusto, in mezzo agli spigoli e agli angoli.
  _Draft? _misplacedParity(_Plan plan) {
    if (!plan.hasParity || plan.cornerMemo.isEmpty) {
      return null;
    }
    final right = plan.edgeMemo.length;
    final letters = [...plan.blocks]..removeAt(right);
    final places = [
      for (var place = 0; place <= letters.length; place++)
        if (place != right) place,
    ];
    final position = places[_random.nextInt(places.length)];
    final blocks = [...letters]..insert(position, plan.blocks[right]);
    return _Draft(
      blocks: blocks,
      kind: BlockKind.parity,
      from: position,
      to: position + 1,
      description: "Parità: l'algoritmo è eseguito nel posto sbagliato",
    );
  }

  /// Un blocco con una mossa sbagliata, mancante o in più, nel setup (o nel
  /// suo annullamento) se [inSetup], altrimenti nell'algoritmo.
  _Draft? _damaged(_Plan plan, _Damage damage, {required bool inSetup}) {
    final candidates = [
      for (var i = 0; i < plan.blocks.length; i++)
        if (inSetup
            ? plan.blocks[i].setup.isNotEmpty
            : plan.blocks[i].algorithm.length >= _minAlgorithmLength)
          i,
    ];
    if (candidates.isEmpty) {
      return null;
    }
    final position = candidates[_random.nextInt(candidates.length)];
    final block = plan.blocks[position];
    final inUndo = inSetup && _random.nextBool();
    final part = !inSetup
        ? block.algorithm
        : inUndo
        ? block.undo
        : block.setup;
    final place = _placeIn(part.length, damage, interior: !inSetup);
    final changed = _changed(part, damage, place);
    final blocks = [...plan.blocks];
    blocks[position] = block.copyWith(
      setup: inSetup && !inUndo ? changed : null,
      algorithm: inSetup ? null : changed,
      undo: inUndo ? changed : null,
    );
    final where = !inSetup
        ? "nell'algoritmo"
        : inUndo
        ? "nell'annullamento del setup"
        : 'nel setup';
    final letter = block.letter;
    return _Draft(
      blocks: blocks,
      kind: block.kind,
      from: position,
      to: position + 1,
      letter: letter,
      description:
          '${_name(block.kind)}${letter == null ? '' : ', lettera $letter'}: '
          '${damage.text} $where',
    );
  }

  /// Il posto di un danno in una parte di [length] mosse: per una mossa
  /// sbagliata o mancante il posto della mossa, per una in più quello davanti
  /// a cui si mette. Con [interior] si evitano le due mosse a ogni estremità.
  int _placeIn(int length, _Damage damage, {required bool interior}) {
    if (damage == _Damage.extra) {
      return interior
          ? 2 + _random.nextInt(length - 3)
          : 1 + _random.nextInt(max(1, length - 1));
    }
    return interior ? 2 + _random.nextInt(length - 4) : _random.nextInt(length);
  }

  /// [part] con il danno [damage] al posto [place].
  List<Move> _changed(List<Move> part, _Damage damage, int place) {
    final head = part.sublist(0, place);
    if (damage == _Damage.wrong) {
      return [...head, _differentFrom(part[place]), ...part.sublist(place + 1)];
    }
    if (damage == _Damage.missing) {
      return [...head, ...part.sublist(place + 1)];
    }
    final before = place > 0 ? part[place - 1] : null;
    final after = place < part.length ? part[place] : null;
    return [...head, _extraBetween(before, after), ...part.sublist(place)];
  }

  /// Un quarto di giro a caso diverso da [move].
  Move _differentFrom(Move move) {
    var candidate = _randomQuarter();
    while (candidate == move) {
      candidate = _randomQuarter();
    }
    return candidate;
  }

  /// Un quarto di giro a caso da mettere tra [before] e [after] senza che
  /// annulli nessuno dei due: una mossa che annulla il vicino farebbe sparire
  /// l'errore invece di aggiungerlo.
  Move _extraBetween(Move? before, Move? after) {
    var candidate = _randomQuarter();
    while (candidate == before?.inverse || candidate == after?.inverse) {
      candidate = _randomQuarter();
    }
    return candidate;
  }

  Move _randomQuarter() => Move(
    Face.values[_random.nextInt(Face.values.length)],
    _random.nextBool() ? Turn.clockwise : Turn.counterclockwise,
  );

  static String _name(BlockKind kind) => switch (kind) {
    BlockKind.edge => 'Spigoli',
    BlockKind.corner => 'Angoli',
    BlockKind.parity => 'Parità',
  };

  static int _lengthOf(Iterable<_Block> blocks) =>
      blocks.fold(0, (total, block) => total + block.moves.length);
}

/// Le mosse come le comunica il cubo: ogni mezzo giro è due quarti di giro
/// uguali, nel verso [half].
List<Move> _quarterTurns(Iterable<Move> moves, Turn half) => [
  for (final move in moves)
    if (move.turn == Turn.half) ...[
      Move(move.face, half),
      Move(move.face, half),
    ] else
      move,
];

/// Come si danneggia una parte di un blocco.
enum _Damage {
  wrong('una mossa sbagliata'),
  missing('una mossa mancante'),
  extra('una mossa in più');

  const _Damage(this.text);

  final String text;
}

/// Un blocco della solve, diviso nelle sue tre parti, tutte in quarti di giro.
final class _Block {
  const _Block({
    required this.kind,
    required this.letter,
    required this.setup,
    required this.algorithm,
    required this.undo,
  });

  final BlockKind kind;

  /// La lettera, o null per la parità.
  final String? letter;

  final List<Move> setup;
  final List<Move> algorithm;
  final List<Move> undo;

  /// Tutte le mosse del blocco, in ordine.
  List<Move> get moves => [...setup, ...algorithm, ...undo];

  /// Lo stesso blocco con le parti date al posto delle sue.
  _Block copyWith({
    List<Move>? setup,
    List<Move>? algorithm,
    List<Move>? undo,
  }) => _Block(
    kind: kind,
    letter: letter,
    setup: setup ?? this.setup,
    algorithm: algorithm ?? this.algorithm,
    undo: undo ?? this.undo,
  );
}

/// La solve corretta di uno scramble: le memo, i blocchi nell'ordine in cui si
/// eseguono (spigoli, parità se serve, angoli) e i cicli delle memo.
final class _Plan {
  const _Plan({
    required this.edgeMemo,
    required this.cornerMemo,
    required this.edgeTrace,
    required this.cornerTrace,
    required this.hasParity,
    required this.half,
    required this.blocks,
  });

  final List<String> edgeMemo;
  final List<String> cornerMemo;
  final MemoTrace edgeTrace;
  final MemoTrace cornerTrace;
  final bool hasParity;

  /// Il verso dei mezzi giri.
  final Turn half;

  final List<_Block> blocks;

  /// Tutte le mosse della solve corretta.
  List<Move> get moves => [for (final block in blocks) ...block.moves];

  /// La memo dei pezzi di [kind] (spigoli o angoli).
  List<String> memoOf(BlockKind kind) =>
      kind == BlockKind.edge ? edgeMemo : cornerMemo;

  /// Il posto in [blocks] del primo blocco di [kind].
  int offsetOf(BlockKind kind) =>
      kind == BlockKind.edge ? 0 : edgeMemo.length + (hasParity ? 1 : 0);

  /// I cicli della memo di [kind]: per ciascuno, il posto della prima lettera
  /// e quello dopo l'ultima. Un ciclo finisce quando il pezzo del buffer
  /// torna nel buffer.
  List<(int, int)> cyclesOf(BlockKind kind) {
    final memo = memoOf(kind);
    var trace = kind == BlockKind.edge ? edgeTrace : cornerTrace;
    final cycles = <(int, int)>[];
    var from = 0;
    for (var index = 0; index < memo.length; index++) {
      trace = trace.after(memo[index]);
      if (trace.nextLetters.length != 1) {
        cycles.add((from, index + 1));
        from = index + 1;
      }
    }
    return cycles;
  }
}

/// Una solve alterata, prima di diventare un [InjectedSolve]: i blocchi come
/// li esegue l'utente e il punto dell'errore, i blocchi da [from] a [to]
/// (escluso).
final class _Draft {
  const _Draft({
    required this.blocks,
    required this.kind,
    required this.from,
    required this.to,
    required this.description,
    this.letter,
    this.other,
  });

  final List<_Block> blocks;
  final BlockKind kind;
  final int from;
  final int to;
  final String description;
  final String? letter;
  final String? other;
}
