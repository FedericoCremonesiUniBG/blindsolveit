import 'package:blindsolveit/entities/cube_clock_fit.dart';

/// Porta in tempo reale l'orologio del cubo sulla scala di quello del
/// telefono, mossa dopo mossa, con una finestra delle ultime mosse.
///
/// Il cubo manda con ogni mossa il suo istante, a intervalli regolari ma su un
/// orologio non calibrato, che si discosta da quello del telefono di qualche
/// frazione per cento e parte da un valore qualsiasi. Il telefono legge invece
/// il suo orologio all'arrivo del messaggio: la velocità è giusta, ma ogni
/// mossa arriva con un ritardo diverso, dovuto al Bluetooth. Ogni mossa ha una
/// coppia (istante del cubo, istante di arrivo); la finestra tiene le ultime
/// [maxMoves] coppie e ne ricava l'istante di ogni nuova mossa sulla scala del
/// telefono:
///
/// - finché le mosse in finestra coprono meno di [minSlopeSpan] millisecondi
///   si usa la media dei ritardi (arrivo meno istante del cubo): la deriva
///   dell'orologio in così poco tempo è trascurabile e la media dà gli
///   intervalli più regolari;
/// - oltre si usa la retta di regressione tra le due scale (come
///   `fitCubeTimestamps`, ma sulle sole mosse in finestra), che corregge anche
///   la deriva.
///
/// Sulla registrazione di un GAN i4 (30 mosse in 3,4 secondi) l'errore
/// quadratico medio degli intervalli tra mosse, rispetto a quelli ricavati a
/// sessione finita, scende da 28,6 ms (istanti di arrivo) a 4,3 ms (prova
/// della card #37). L'istante ottenuto vale solo come differenza tra due
/// mosse: contiene il ritardo medio di arrivo.
class CubeClockWindow {
  /// Crea una finestra vuota. [maxMoves] è il numero di mosse che ricorda;
  /// [minSlopeSpan] è il tempo del cubo, in millisecondi, che le mosse in
  /// finestra devono coprire perché si usi la retta.
  CubeClockWindow({this.maxMoves = 30, this.minSlopeSpan = 10000})
    : assert(maxMoves >= 1),
      assert(minSlopeSpan >= 1);

  final int maxMoves;
  final int minSlopeSpan;

  final List<int> _cubeTimestamps = [];
  final List<int> _phoneTimestamps = [];

  /// Quante mosse ci sono in finestra.
  int get length => _cubeTimestamps.length;

  /// Aggiunge una mossa, con il suo istante sull'orologio del cubo e quello
  /// di arrivo sul telefono (in millisecondi), e restituisce il suo istante
  /// sulla scala del telefono.
  ///
  /// Se l'istante del cubo è minore di quello della mossa precedente il cubo
  /// ha fatto ripartire il suo orologio: la finestra si svuota e riparte da
  /// questa mossa, il cui istante è quello di arrivo.
  int add({required int cubeTimestamp, required int phoneTimestamp}) {
    if (_cubeTimestamps.isNotEmpty && cubeTimestamp < _cubeTimestamps.last) {
      clear();
    }
    _cubeTimestamps.add(cubeTimestamp);
    _phoneTimestamps.add(phoneTimestamp);
    if (_cubeTimestamps.length > maxMoves) {
      _cubeTimestamps.removeAt(0);
      _phoneTimestamps.removeAt(0);
    }
    final span = _cubeTimestamps.last - _cubeTimestamps.first;
    if (span < minSlopeSpan) {
      return _fromMeanDelay(cubeTimestamp);
    }
    return _fromRegression(cubeTimestamp);
  }

  /// Svuota la finestra, per esempio a una nuova connessione.
  void clear() {
    _cubeTimestamps.clear();
    _phoneTimestamps.clear();
  }

  /// L'istante del cubo più il ritardo medio, cioè la media delle differenze
  /// tra istante di arrivo e istante del cubo.
  int _fromMeanDelay(int cubeTimestamp) {
    var sum = 0;
    for (var i = 0; i < length; i++) {
      sum += _phoneTimestamps[i] - _cubeTimestamps[i];
    }
    return (cubeTimestamp + sum / length).round();
  }

  /// La retta tra l'orologio del cubo e quello del telefono. Gli istanti sono
  /// misurati dalla prima mossa in finestra: i valori dell'orologio del cubo
  /// arrivano a miliardi, e nei prodotti della regressione la precisione di un
  /// numero decimale non basterebbe.
  int _fromRegression(int cubeTimestamp) {
    final firstCube = _cubeTimestamps.first;
    final firstPhone = _phoneTimestamps.first;
    final line = linearRegression(
      [for (final cube in _cubeTimestamps) cube - firstCube],
      [for (final phone in _phoneTimestamps) phone - firstPhone],
    );
    final elapsed = cubeTimestamp - firstCube;
    return (firstPhone + line.slope * elapsed + line.intercept).round();
  }
}
