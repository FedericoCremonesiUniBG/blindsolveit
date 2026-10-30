import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';

/// Lo stato del cubo come lo mostra lo sviluppo piatto: le sei facce
/// affiancate, ognuna con le sue nove caselle.
///
/// Il colore di una casella è indicato con la [Face] il cui centro ha quel
/// colore: in un cubo risolto le nove caselle della faccia [Face.up] sono tutte
/// [Face.up], e così via. Quale colore dello schermo corrisponda a ogni faccia
/// lo decide la schermata.
final class FlatNet {
  const FlatNet._(this._facelets);

  /// Lo sviluppo piatto di [state].
  factory FlatNet.fromState(CubeState state) {
    final facelets = kociembaFacelets(
      cp: state.cornerPermutation,
      co: state.cornerOrientation,
      ep: state.edgePermutation,
      eo: state.edgeOrientation,
    );
    return FlatNet._(facelets);
  }

  /// I 54 colori nell'ordine di Kociemba, uno per lettera: le facce U, R, F, D,
  /// L, B, e dentro ogni faccia le nove caselle.
  final String _facelets;

  /// I colori delle nove caselle di [face], per righe e dall'alto a sinistra,
  /// con la faccia vista da fuori.
  ///
  /// L'alto è il lato verso la faccia U per le facce R, F, L e B; per la faccia
  /// U è il lato verso la B, per la D è il lato verso la F. È la disposizione
  /// dello sviluppo a croce, con la U sopra la F e la D sotto.
  List<Face> colorsOf(Face face) => [
    for (var i = 0; i < 9; i++) _faceWithLetter(_facelets[face.index * 9 + i]),
  ];

  static Face _faceWithLetter(String letter) =>
      Face.values.firstWhere((face) => face.letter == letter);

  @override
  bool operator ==(Object other) =>
      other is FlatNet && other._facelets == _facelets;

  @override
  int get hashCode => _facelets.hashCode;

  @override
  String toString() => 'FlatNet($_facelets)';
}
