import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';

import 'entity_shortcuts.dart';
import 'memo_states.dart';

// Tratti e stati di prova per i test del confronto delle lettere e della
// classificazione delle cause: i tratti di una solve scritti in breve e due
// cubi con memo diverse.

/// I tratti di una solve scritti in breve, separati da spazi: `eF` è un blocco
/// di spigoli con la lettera F, `cG` uno di angoli con la lettera G, `P` la
/// parità e `?` un tratto non riconosciuto. Ogni tratto ha dieci mosse.
List<ExecutionSegment> segmentsFrom(String notation) {
  return solveFrom(notation).segments;
}

/// [count] mosse di prova qualunque: giri orari di U.
List<Move> fillerMoves(int count) {
  return List<Move>.filled(count, const Move(Face.up, Turn.clockwise));
}

/// I tratti e le mosse di una solve scritta in breve come in [segmentsFrom].
///
/// I blocchi riconosciuti hanno dieci mosse qualunque ([fillerMoves]). I
/// tratti non riconosciuti hanno le mosse di [stretches], uno per ogni `?` e
/// nell'ordine in cui compaiono; se ne mancano, dieci mosse qualunque.
({List<ExecutionSegment> segments, List<Move> moves}) solveFrom(
  String notation, [
  List<List<Move>> stretches = const [],
]) {
  final segments = <ExecutionSegment>[];
  final moves = <Move>[];
  var stretch = 0;
  if (notation.isNotEmpty) {
    for (final token in notation.split(' ')) {
      final start = moves.length;
      if (token == '?') {
        moves.addAll(
          stretch < stretches.length ? stretches[stretch] : fillerMoves(10),
        );
        stretch++;
        segments.add(UnrecognizedStretch(start: start, end: moves.length));
        continue;
      }
      moves.addAll(fillerMoves(10));
      final end = moves.length;
      segments.add(switch (token) {
        'P' => RecognizedBlock(start: start, end: end, kind: BlockKind.parity),
        _ => RecognizedBlock(
          start: start,
          end: end,
          kind: token[0] == 'e' ? BlockKind.edge : BlockKind.corner,
          letter: token.substring(1),
        ),
      });
    }
  }
  return (segments: segments, moves: moves);
}

/// I tratti di una solve che esegue le lettere [edges], la parità se
/// [parity] e le lettere [corners], nell'ordine in cui si eseguono.
List<ExecutionSegment> segmentsOf(
  List<String> edges,
  List<String> corners, {
  int parity = 0,
}) {
  return segmentsFrom(
    [
      for (final letter in edges) 'e$letter',
      for (var i = 0; i < parity; i++) 'P',
      for (final letter in corners) 'c$letter',
    ].join(' '),
  );
}

/// Un cubo con tre spigoli e tre angoli scambiati in un ciclo che passa dal
/// buffer: ha una sola memo plausibile per gli spigoli e una per gli angoli,
/// entrambe di due lettere, e non ha bisogno della parità.
CubeState threeCycles() {
  return stateFromPieces(
    [
      for (var i = 0; i < 8; i++)
        switch (i) {
          CornerPlace.ulb => CornerPlace.ufl,
          CornerPlace.ufl => CornerPlace.urf,
          CornerPlace.urf => CornerPlace.ulb,
          _ => i,
        },
    ],
    List.filled(8, 0),
    [
      for (var i = 0; i < 12; i++)
        switch (i) {
          EdgePlace.ur => EdgePlace.ul,
          EdgePlace.ul => EdgePlace.uf,
          EdgePlace.uf => EdgePlace.ur,
          _ => i,
        },
    ],
    List.filled(12, 0),
  );
}

/// Un cubo con due spigoli scambiati e due angoli scambiati, tutti lontani dal
/// buffer: servono la parità, tre lettere di spigoli (quattro memo plausibili)
/// e tre di angoli (sei memo plausibili).
CubeState swaps() {
  return stateFromPieces(
    [
      for (var i = 0; i < 8; i++)
        switch (i) {
          CornerPlace.ufl => CornerPlace.ubr,
          CornerPlace.ubr => CornerPlace.ufl,
          _ => i,
        },
    ],
    List.filled(8, 0),
    [
      for (var i = 0; i < 12; i++)
        switch (i) {
          EdgePlace.uf => EdgePlace.ul,
          EdgePlace.ul => EdgePlace.uf,
          _ => i,
        },
    ],
    List.filled(12, 0),
  );
}

/// Un cubo con due cicli di tre spigoli e gli angoli a posto: un ciclo passa
/// dal buffer e l'altro no. La memo degli spigoli ha sei lettere (due lettere
/// per il ciclo del buffer e quattro per l'altro, che si apre da uno qualsiasi
/// dei suoi sei sticker), non ci sono angoli da memorizzare e la parità non
/// serve.
CubeState twoEdgeCycles() {
  return edgesAt({
    EdgePlace.ur: EdgePlace.ul,
    EdgePlace.ul: EdgePlace.uf,
    EdgePlace.uf: EdgePlace.ur,
    EdgePlace.dr: EdgePlace.df,
    EdgePlace.df: EdgePlace.dl,
    EdgePlace.dl: EdgePlace.dr,
  });
}
