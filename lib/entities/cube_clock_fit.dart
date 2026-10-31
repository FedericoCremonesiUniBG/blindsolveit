import 'package:blindsolveit/entities/move.dart';

/// Mossa con i suoi due istanti: quello letto sull'orologio del telefono
/// all'arrivo del messaggio e quello dell'orologio interno del cubo.
///
/// Un istante è null per le mosse perse e poi recuperate dalla cronologia del
/// cubo, che non hanno un istante di arrivo significativo.
class ClockedMove {
  const ClockedMove({
    required this.move,
    required this.phoneTimestamp,
    required this.cubeTimestamp,
  });

  /// La mossa nella forma del cubo.
  final Move move;

  /// Istante di arrivo sul telefono, in millisecondi.
  final int? phoneTimestamp;

  /// Istante secondo l'orologio del cubo, in millisecondi.
  final int? cubeTimestamp;
}

/// Retta di regressione lineare ai minimi quadrati:
/// y = pendenza * x + intercetta.
///
/// Le coppie in cui manca x oppure y sono ignorate. Se i valori x sono tutti
/// uguali la pendenza vale 1; senza coppie valide l'intercetta vale 0.
/// Traduzione di `linregress` di gan-web-bluetooth (Andy Fedotov, licenza MIT).
({double slope, double intercept}) linearRegression(
  List<int?> xs,
  List<int?> ys,
) {
  var sumX = 0.0;
  var sumY = 0.0;
  var sumXY = 0.0;
  var sumXX = 0.0;
  var count = 0;
  for (var i = 0; i < xs.length; i++) {
    final x = xs[i];
    final y = ys[i];
    if (x == null || y == null) continue;
    count++;
    sumX += x;
    sumY += y;
    sumXY += x.toDouble() * y;
    sumXX += x.toDouble() * x;
  }
  final varianceX = count * sumXX - sumX * sumX;
  final covariance = count * sumXY - sumX * sumY;
  final slope = varianceX < 1e-3 ? 1.0 : covariance / varianceX;
  final intercept = count < 1 ? 0.0 : sumY / count - slope * sumX / count;
  return (slope: slope, intercept: intercept);
}

/// Porta gli istanti dell'orologio del cubo sulla scala dell'orologio del
/// telefono, a sessione finita. Mentre le mosse arrivano lo fa
/// `CubeClockWindow`, con le sole mosse più recenti.
///
/// L'orologio del cubo non è calibrato e si discosta di qualche frazione per
/// cento da quello del telefono, ma ha intervalli regolari. Gli istanti di
/// arrivo sul telefono hanno la velocità giusta ma ritardi variabili, dovuti
/// alla trasmissione Bluetooth. Una regressione lineare tra i due dà istanti
/// regolari e con la scala giusta. Il risultato è relativo alla prima mossa,
/// che vale 0. Per le mosse perse (istante del cubo null) si usa quello della
/// mossa vicina più o meno 50 ms. Traduzione di `cubeTimestampLinearFit` di
/// gan-web-bluetooth (Andy Fedotov, licenza MIT).
List<ClockedMove> fitCubeTimestamps(List<ClockedMove> moves) {
  if (moves.isEmpty) return [];

  final cube = moves.map((m) => m.cubeTimestamp).toList();
  for (var i = cube.length - 1; i > 0; i--) {
    final next = cube[i];
    if (next != null && cube[i - 1] == null) cube[i - 1] = next - 50;
  }
  for (var i = 0; i < cube.length - 1; i++) {
    final previous = cube[i];
    if (previous != null && cube[i + 1] == null) cube[i + 1] = previous + 50;
  }
  final times = cube.whereType<int>().toList();
  if (times.length != moves.length) {
    throw ArgumentError("Nessuna mossa ha l'istante dell'orologio del cubo");
  }

  final line = linearRegression(
    times,
    moves.map((m) => m.phoneTimestamp).toList(),
  );
  int toPhoneScale(int cubeTimestamp) =>
      (line.slope * cubeTimestamp + line.intercept).round();
  final first = toPhoneScale(times.first);
  return [
    for (var i = 0; i < moves.length; i++)
      ClockedMove(
        move: moves[i].move,
        phoneTimestamp: moves[i].phoneTimestamp,
        cubeTimestamp: toPhoneScale(times[i]) - first,
      ),
  ];
}

/// Scarto in percentuale tra l'orologio del cubo e quello del telefono, con
/// tre decimali: positivo se il cubo è più veloce, negativo se è più lento.
/// Traduzione di `cubeTimestampCalcSkew` di gan-web-bluetooth (Andy Fedotov,
/// licenza MIT).
double cubeClockSkewPercent(List<ClockedMove> moves) {
  if (moves.isEmpty) return 0;
  final line = linearRegression(
    moves.map((m) => m.phoneTimestamp).toList(),
    moves.map((m) => m.cubeTimestamp).toList(),
  );
  return ((line.slope - 1) * 100000).round() / 1000;
}
