import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Come è andata la scrittura di una parola con
/// [WordAssociationManager.write].
enum WordAssociationSaveResult {
  /// La parola è in uso e salvata sul telefono.
  saved,

  /// La coppia non ha più la parola (il testo era vuoto) e il telefono lo sa.
  cleared,

  /// La modifica vale per questa sessione, ma il salvataggio sul telefono non
  /// è riuscito.
  notPersisted,

  /// La parola supera [WordAssociations.maxWordLength] caratteri: non è
  /// cambiato niente.
  tooLong,
}

/// Tiene le associazioni tra coppie di lettere e parole e le salva sul
/// telefono.
///
/// Le associazioni vengono lette dal deposito con [load] e da lì in poi sono
/// quelle in memoria ([current]): ogni scrittura le cambia e le salva tutte,
/// con un'unica operazione del deposito. Non ci sono associazioni
/// predefinite. Il manager non cerca duplicati: due coppie possono avere la
/// stessa parola. Serve a tutte le attività sulle associazioni (la modifica,
/// l'esercizio, l'esportazione), ognuna con il suo manager, letto quando
/// l'attività si apre.
class WordAssociationManager {
  /// Crea il manager sul deposito [_repository]. Le associazioni partono
  /// vuote finché non si chiama [load].
  WordAssociationManager(this._repository);

  final IUserDataRepository _repository;
  WordAssociations _current = WordAssociations.empty;

  /// Le associazioni in uso adesso.
  WordAssociations get current => _current;

  /// Legge le associazioni salvate e le mette in uso, al posto di quelle che
  /// c'erano. Lancia l'errore del deposito se non si leggono (il database non
  /// risponde, il dato è rovinato): in quel caso le associazioni in uso non
  /// cambiano.
  Future<void> load() async {
    _current = await _repository.loadWordAssociations();
  }

  /// Scrive [text] come parola della [pair]: la mette in uso e salva tutte le
  /// associazioni. Il testo si scrive senza gli spazi in testa e in coda e
  /// con gli spazi interni ridotti a uno (vedi [WordAssociations.normalize]);
  /// se resta vuoto la coppia perde la sua parola.
  ///
  /// Dà l'esito (vedi [WordAssociationSaveResult]); con `tooLong` non cambia
  /// niente. Con `notPersisted` la modifica resta in uso fino alla chiusura
  /// dell'app. Non lancia mai.
  Future<WordAssociationSaveResult> write(LetterPair pair, String text) async {
    final word = WordAssociations.normalize(text);
    if (word.length > WordAssociations.maxWordLength) {
      return WordAssociationSaveResult.tooLong;
    }
    _current = _current.replaced(pair, word);
    try {
      await _repository.saveWordAssociations(_current);
    } on Object {
      return WordAssociationSaveResult.notPersisted;
    }
    return word.isEmpty
        ? WordAssociationSaveResult.cleared
        : WordAssociationSaveResult.saved;
  }
}
