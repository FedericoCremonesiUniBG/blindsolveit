import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';

/// Dei dati di setup moves e algoritmi scritti in notazione, dove ciò che non
/// si dà è vuoto: nessun setup né scorciatoia, algoritmi di scambio senza
/// mosse e una sola variante di parità, anch'essa senza mosse.
///
/// Serve ai test che vogliono pochi dati noti invece di quelli di default.
SetupMovesData setupMovesDataOf({
  Map<String, String> edgeSetups = const {},
  Map<String, String> cornerSetups = const {},
  Map<String, List<String>> edgeShortcuts = const {},
  String edgeAlgorithm = '',
  String cornerAlgorithm = '',
  List<String> parity = const [''],
}) {
  return SetupMovesData(
    edgeSetups: {
      for (final MapEntry(:key, :value) in edgeSetups.entries)
        key: SetupAlgorithm.parse(value),
    },
    cornerSetups: {
      for (final MapEntry(:key, :value) in cornerSetups.entries)
        key: SetupAlgorithm.parse(value),
    },
    edgeShortcuts: {
      for (final MapEntry(:key, :value) in edgeShortcuts.entries)
        key: [for (final notation in value) SetupAlgorithm.parse(notation)],
    },
    edgeAlgorithm: SetupAlgorithm.parse(edgeAlgorithm),
    cornerAlgorithm: SetupAlgorithm.parse(cornerAlgorithm),
    parityAlgorithms: [
      for (final notation in parity) SetupAlgorithm.parse(notation),
    ],
  );
}
