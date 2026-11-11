/// Scrive un tempo del tentativo come lo mostra la schermata: `3.700` sotto il
/// minuto, `1:03.005` da un minuto in su. I minuti continuano a contare oltre
/// l'ora (`65:00.000`).
///
/// [decimals] è il numero di cifre dopo il punto, da 1 a 3: le cifre in più si
/// tagliano senza arrotondare, così un tempo non anticipa mai il successivo.
/// Il cronometro che corre ne mostra una, il risultato tre.
String formatAttemptTime(Duration time, {int decimals = 3}) {
  assert(decimals >= 1 && decimals <= 3, 'decimals deve stare tra 1 e 3');
  final minutes = time.inMinutes;
  final seconds = time.inSeconds % 60;
  final fraction = (time.inMilliseconds % 1000)
      .toString()
      .padLeft(3, '0')
      .substring(0, decimals);
  if (minutes == 0) {
    return '$seconds.$fraction';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}.$fraction';
}
