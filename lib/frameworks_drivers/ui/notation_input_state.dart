import 'package:flutter/foundation.dart';

import 'package:blindsolveit/entities/written_move.dart';

/// Un tasto della tastiera della notazione: sedici in tutto, nell'ordine in
/// cui li mostra [NotationInput]. I tasti sono solo i simboli e i segni che la
/// notazione ammette, così non si possono scrivere mosse che non esistono.
enum NotationKey {
  up('U'),
  down('D'),
  left('L'),
  right('R'),
  front('F'),
  back('B'),
  wide('w'),
  middle('M'),
  equator('E'),
  standing('S'),
  axisX('x'),
  axisY('y'),
  axisZ('z'),
  prime("'"),
  twice('2'),
  thrice('3');

  const NotationKey(this.label);

  /// Ciò che il tasto scrive, e la scritta sul tasto.
  final String label;

  /// Vero se il tasto comincia una mossa nuova: le sei facce, gli strati
  /// centrali e le rotazioni. Gli altri quattro tasti (la w, l'apostrofo, il 2
  /// e il 3) cambiano la mossa appena scritta.
  bool get startsMove => switch (this) {
    NotationKey.wide ||
    NotationKey.prime ||
    NotationKey.twice ||
    NotationKey.thrice => false,
    _ => true,
  };
}

/// Le lettere delle sei facce, le sole a cui la w può seguire.
const _faceLetters = 'UDLRFB';

/// Una scrittura che finisce con una lettera: senza numero né apostrofo.
final _endsWithLetterPattern = RegExp(r'[A-Za-z]$');

/// Una scrittura di mossa: tutto ciò che sta tra due spazi.
final _wordPattern = RegExp(r'\S+');

/// Il testo della notazione che l'utente compone con la tastiera, mossa per
/// mossa.
///
/// Tiene le mosse come una lista di scritture (`R`, `Uw'`, `M2`) e lo spazio
/// tra una mossa e l'altra lo mette da solo: un tasto che comincia una mossa
/// ne apre una nuova, gli altri la completano. Ogni tasto è attivo solo se il
/// risultato resta una mossa valida (vedi [canPress]): dopo `R` si può
/// scrivere `w`, `'`, `2` o `3`, dopo `R'` nessun segno, e senza mosse nessun
/// segno. Per questo il testo di [text] è sempre leggibile da
/// `WrittenMove.parseAll`, e [moves] non lancia mai.
///
/// Non sa niente di schermate né del cubo: è lo stato che [NotationInput]
/// disegna e che chi lo crea legge, con [text] e [moves], quando serve la
/// notazione (la riscrittura della trascrizione, e in seguito setup moves e
/// algoritmi). Avvisa chi lo ascolta a ogni cambiamento.
///
/// Lo stato che arriva da fuori, con il costruttore o con [replace], si
/// accetta solo se è già una notazione valida: la tastiera non ripara testi
/// sbagliati.
final class NotationInputState extends ChangeNotifier {
  /// Crea lo stato con le mosse di [initial], separate da spazi o a capo.
  /// Senza [initial] parte vuoto.
  ///
  /// Le mosse restano come sono scritte (`u` e `R3` non si cambiano), con uno
  /// spazio solo tra l'una e l'altra. Lancia [FormatException] se una mossa
  /// non è valida.
  NotationInputState([String initial = '']) : _tokens = _tokensOf(initial);

  final List<String> _tokens;

  /// La notazione scritta finora, con le mosse separate da uno spazio.
  String get text => _tokens.join(' ');

  /// Vero se non c'è nessuna mossa.
  bool get isEmpty => _tokens.isEmpty;

  /// Le mosse scritte finora, lette dalla notazione.
  List<WrittenMove> get moves => WrittenMove.parseAll(text);

  /// Vero se [key] si può premere adesso: i tasti che cominciano una mossa
  /// sempre; la w solo dopo una faccia che non ha già w né segno; l'apostrofo
  /// se l'ultima mossa non ne ha già uno; il 2 e il 3 solo se l'ultima mossa
  /// non ha ancora un numero né un apostrofo. Senza mosse nessun segno.
  bool canPress(NotationKey key) {
    if (key.startsMove) {
      return true;
    }
    if (_tokens.isEmpty) {
      return false;
    }
    final last = _tokens.last;
    return switch (key) {
      NotationKey.wide => last.length == 1 && _faceLetters.contains(last),
      NotationKey.prime => !last.endsWith("'"),
      _ => _endsWithLetter(last),
    };
  }

  /// Preme [key]: una mossa nuova, o una modifica dell'ultima. Non fa niente,
  /// e non avvisa nessuno, se il tasto non è attivo.
  void press(NotationKey key) {
    if (!canPress(key)) {
      return;
    }
    if (key.startsMove) {
      _tokens.add(key.label);
    } else {
      _tokens[_tokens.length - 1] = '${_tokens.last}${key.label}';
    }
    notifyListeners();
  }

  /// Toglie l'ultimo carattere scritto: un segno, la w o, se la mossa è solo
  /// il simbolo, la mossa intera. Non fa niente senza mosse.
  void backspace() {
    if (_tokens.isEmpty) {
      return;
    }
    final last = _tokens.removeLast();
    if (last.length > 1) {
      _tokens.add(last.substring(0, last.length - 1));
    }
    notifyListeners();
  }

  /// Toglie tutte le mosse. Non fa niente se non ce ne sono.
  void clear() {
    if (_tokens.isEmpty) {
      return;
    }
    _tokens.clear();
    notifyListeners();
  }

  /// Sostituisce tutto il testo con le mosse di [notation], come il
  /// costruttore. Lancia [FormatException], senza cambiare niente, se una
  /// mossa non è valida. Non avvisa se il testo non cambia.
  void replace(String notation) {
    final tokens = _tokensOf(notation);
    if (listEquals(tokens, _tokens)) {
      return;
    }
    _tokens
      ..clear()
      ..addAll(tokens);
    notifyListeners();
  }

  /// Vero se [token] finisce con una lettera, cioè non ha né numero né
  /// apostrofo.
  static bool _endsWithLetter(String token) =>
      _endsWithLetterPattern.hasMatch(token);

  /// Le mosse di [notation] come scritture separate, dopo averne controllato
  /// la validità.
  static List<String> _tokensOf(String notation) {
    WrittenMove.parseAll(notation);
    return [for (final match in _wordPattern.allMatches(notation)) match[0]!];
  }
}
