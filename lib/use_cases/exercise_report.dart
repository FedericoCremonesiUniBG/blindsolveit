import 'package:blindsolveit/entities/block_split.dart';

/// Una riga del resoconto di una domanda: le mosse di una parte del blocco, in
/// notazione.
final class ExerciseLine {
  /// Crea la riga con il [text] delle mosse. La [part] manca quando le mosse
  /// non sono divise in parti.
  const ExerciseLine({this.part, required this.text});

  /// La parte del blocco (setup, algoritmo, annullamento), o null.
  final BlockPart? part;

  /// Le mosse in notazione, separate da uno spazio.
  final String text;

  @override
  bool operator ==(Object other) =>
      other is ExerciseLine && other.part == part && other.text == text;

  @override
  int get hashCode => Object.hash(part, text);

  @override
  String toString() => 'ExerciseLine(${part?.name}, $text)';
}

/// Il resoconto di una domanda a cui si è risposto: le mosse eseguite sul cubo
/// e quelle salvate in app, a confronto.
final class ExerciseReport {
  /// Crea il resoconto.
  const ExerciseReport({
    required this.performed,
    required this.saved,
    required this.otherConvention,
  });

  /// Le mosse eseguite sul cubo, nella forma del cubo (solo mosse di faccia,
  /// con i nomi che vede chi tiene il cubo). Divise in setup, algoritmo e
  /// annullamento solo se la risposta è giusta; altrimenti una riga sola, senza
  /// parte. Vuota se non è stata eseguita nessuna mossa.
  final List<ExerciseLine> performed;

  /// Le mosse salvate in app, nella forma scritta, divise nelle parti. Se la
  /// risposta è giusta c'è solo il modo che l'utente ha eseguito; altrimenti
  /// ci sono tutti i modi accettati, uno dopo l'altro.
  final List<List<ExerciseLine>> saved;

  /// Vero se la risposta è giusta ma le mosse salvate usano una convenzione
  /// diversa da quella del cubo (wide, strati centrali, rotazioni): le due
  /// liste coincidono e cambia soltanto come si scrivono.
  final bool otherConvention;
}
