import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';

/// Un modo di sbagliare una solve con Old Pochmann: la causa che si vuole
/// simulare e il modo in cui si altera una solve corretta.
///
/// Ogni causa dei requisiti ha almeno uno scenario. Le cause che cambiano una
/// lettera hanno uno scenario per ciascun modo di sbagliarla, e quelle di
/// esecuzione hanno uno scenario per ogni tipo di danno alle mosse.
///
/// Le mosse di una lettera sbagliata sono le stesse per [memoWrongLetter],
/// [recallSimilarLetter] e [wrongSetupLetter]: dalle sole mosse non si
/// distinguono, e l'analisi le dà tutte e tre come ipotesi. Gli scenari
/// differiscono per come si sceglie la lettera sbagliata.
enum InjectionScenario {
  /// Una lettera della memo è sostituita da una lettera qualsiasi.
  memoWrongLetter(ErrorCause.memo, 'lettera memorizzata sbagliata'),

  /// Una lettera è sostituita da una vicina nell'alfabeto dello schema (la V
  /// al posto della W).
  recallSimilarLetter(ErrorCause.recall, 'lettera richiamata vicina'),

  /// Una lettera in mezzo a un ciclo non si esegue.
  recallLostLetter(ErrorCause.recall, 'lettera persa in esecuzione'),

  /// Si esegue il setup di una lettera che ne ha uno simile.
  wrongSetupLetter(ErrorCause.wrongSetup, "setup di un'altra lettera"),

  /// Un ciclo intero di lettere non è memorizzato: i suoi pezzi restano dove
  /// sono.
  forgottenCycle(ErrorCause.forgottenPieces, 'ciclo di pezzi dimenticato'),

  /// L'algoritmo di parità serve e non si esegue.
  parityForgotten(ErrorCause.parityError, 'parità dimenticata'),

  /// L'algoritmo di parità si esegue e non serve.
  parityUnneeded(ErrorCause.parityError, 'parità eseguita senza bisogno'),

  /// L'algoritmo di parità serve e si esegue, ma non in mezzo alle esecuzioni
  /// degli spigoli e degli angoli.
  parityMisplaced(
    ErrorCause.parityError,
    'parità eseguita nel posto sbagliato',
  ),

  /// Una mossa del setup o del suo annullamento è sbagliata.
  setupWrongMove(ErrorCause.setupExecution, 'setup: mossa sbagliata'),

  /// Una mossa del setup o del suo annullamento manca.
  setupMissingMove(ErrorCause.setupExecution, 'setup: mossa mancante'),

  /// Una mossa del setup o del suo annullamento è in più.
  setupExtraMove(ErrorCause.setupExecution, 'setup: mossa in più'),

  /// Una mossa dell'algoritmo è sbagliata.
  algorithmWrongMove(
    ErrorCause.algorithmExecution,
    'algoritmo: mossa sbagliata',
  ),

  /// Una mossa dell'algoritmo manca.
  algorithmMissingMove(
    ErrorCause.algorithmExecution,
    'algoritmo: mossa mancante',
  ),

  /// Una mossa dell'algoritmo è in più.
  algorithmExtraMove(ErrorCause.algorithmExecution, 'algoritmo: mossa in più');

  const InjectionScenario(this.cause, this.label);

  /// La causa che lo scenario simula.
  final ErrorCause cause;

  /// Una breve descrizione dello scenario, per la tabella dei risultati.
  final String label;
}

/// Una solve con un errore iniettato: lo scramble, le mosse come le
/// comunicherebbe il cubo e il punto in cui l'errore è stato messo.
///
/// Nasce da una solve corretta di Old Pochmann, alterata secondo uno
/// [InjectionScenario]. Il cubo finisce sempre con un DNF: le solve che
/// l'alterazione lascerebbe risolte o a una mossa dal risolto non si
/// generano.
final class InjectedSolve {
  /// Crea una solve con un errore iniettato. Le liste si copiano e non si
  /// possono modificare.
  ///
  /// Lancia un [AssertionError] (solo con le asserzioni attive) se le mosse
  /// del punto non sono in ordine o escono dalle [moves].
  InjectedSolve({
    required this.scenario,
    required List<Move> scramble,
    required List<Move> moves,
    required this.kind,
    required this.firstMove,
    required this.endMove,
    required this.description,
    this.letter,
    this.other,
  }) : scramble = List<Move>.unmodifiable(scramble),
       moves = List<Move>.unmodifiable(moves),
       assert(
         firstMove >= 0 && endMove >= firstMove && endMove <= moves.length,
         'Le mosse del punto non sono in ordine',
       );

  /// Lo scenario di iniezione.
  final InjectionScenario scenario;

  /// Lo scramble, nella forma del cubo.
  final List<Move> scramble;

  /// Le mosse dell'esecuzione, nella forma del cubo e in quarti di giro come
  /// le comunica il cubo.
  final List<Move> moves;

  /// Il tipo di blocco dell'errore: spigoli, angoli o parità.
  final BlockKind kind;

  /// La prima mossa del blocco danneggiato, o il posto in cui doveva
  /// cominciare il blocco che manca.
  final int firstMove;

  /// Una dopo l'ultima mossa del blocco danneggiato; come [firstMove] se il
  /// blocco manca.
  final int endMove;

  /// Che cosa è stato fatto, in una riga.
  final String description;

  /// La lettera della memo interessata (quella giusta, per una lettera
  /// sostituita), o null per la parità.
  final String? letter;

  /// La lettera eseguita al posto di [letter], solo per le lettere sostituite.
  final String? other;

  /// La causa simulata.
  ErrorCause get cause => scenario.cause;

  /// Il tentativo che ha eseguito questa solve con le [preferences], per
  /// darlo all'analisi.
  ///
  /// Gli istanti sono inventati: la memo finisce a 1300, la prima mossa è a
  /// 2000 e le altre seguono ogni 100 ms. Senza mosse l'esecuzione non è
  /// cominciata.
  Attempt toAttempt(AttemptPreferences preferences) {
    return Attempt(
      scramble: scramble,
      preferences: preferences,
      moves: [
        for (var i = 0; i < moves.length; i++)
          TimedMove(moves[i], 2000 + 100 * i),
      ],
      memoStartedAt: 1300,
      executionStartedAt: moves.isEmpty ? null : 2000,
      endedAt: 3000 + 100 * moves.length,
    );
  }

  /// Vero se [point] è nel punto dell'errore: stesso tipo di blocco (se il
  /// punto ne ha uno) e mosse che si toccano. Un punto più largo (un tratto
  /// che comprende anche i blocchi vicini) lo contiene, e un blocco mancante
  /// ha il punto negli estremi dei vicini. Un punto senza tipo (un tratto
  /// non assegnato) conta solo per le mosse.
  bool isLocatedBy(ErrorPoint point) =>
      (point.kind == null || point.kind == kind) &&
      point.firstMove <= endMove &&
      point.endMove >= firstMove;

  @override
  String toString() =>
      'InjectedSolve(${scenario.name}, moves $firstMove..$endMove, '
      '$description)';
}
