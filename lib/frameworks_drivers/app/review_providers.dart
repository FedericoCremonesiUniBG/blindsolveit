import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';

// I provider della revisione e dello storico delle solve (card #73). Come in
// `user_data_providers.dart`, la lettura dal database è asincrona e la
// schermata aspetta che il provider sia pronto.

/// Il tentativo salvato con l'id dato, riletto dal deposito: `null` se nessun
/// tentativo ha quell'id. Si rilegge a ogni apertura della revisione, perché
/// la nota può essere cambiata, e si scarta quando nessuna schermata lo usa.
final savedAttemptProvider = FutureProvider.autoDispose
    .family<SavedAttempt?, int>((ref, id) async {
      final repository = await ref.watch(userDataRepositoryProvider.future);
      return repository.loadAttempt(id);
    });

/// I riepiloghi di tutte le solve salvate, dalla più recente alla più
/// vecchia: l'elenco dello storico. Si rilegge a ogni apertura dello storico e
/// quando una nota cambia ([saveNoteProvider]).
final attemptSummariesProvider =
    FutureProvider.autoDispose<List<AttemptSummary>>((ref) async {
      final repository = await ref.watch(userDataRepositoryProvider.future);
      return repository.loadSummaries();
    });

/// Chi costruisce la revisione di una solve salvata. Non ha stato: i test lo
/// sostituiscono solo per controllare che la schermata lo usi.
final solveReviewPresenterProvider = Provider<SolveReviewPresenter>(
  (ref) => const SolveReviewPresenter(),
);

/// Scrive la nota della solve con l'id dato: il testo libero e le cause che
/// l'utente ha scelto (nessuna, una o più). Dà `true` se la nota è stata
/// scritta e `false` se la solve non esiste più; se il database dà errore,
/// l'errore arriva a chi chiama.
typedef SaveNote = Future<bool> Function(
  int id, {
  required String note,
  required Set<ErrorCause> causes,
});

/// Chi scrive la nota di una solve. Dopo una scrittura riuscita fa rileggere
/// lo storico, così l'elenco mostra la nota nuova. Non rilegge la solve
/// aperta nella revisione: la schermata tiene già il testo appena scritto, e
/// un'altra lettura la rifarebbe da capo, con la riproduzione.
final saveNoteProvider = Provider<SaveNote>((ref) {
  return (
    int id, {
    required String note,
    required Set<ErrorCause> causes,
  }) async {
    final repository = await ref.read(userDataRepositoryProvider.future);
    final written = await repository.saveNote(id, note: note, causes: causes);
    if (written) {
      ref.invalidate(attemptSummariesProvider);
    }
    return written;
  };
});

/// Toglie dal deposito la solve con l'id dato, con le sue mosse e la sua
/// nota. Dà `true` se la solve esisteva ed è stata tolta e `false` se non
/// esisteva già più; se il database dà errore, l'errore arriva a chi chiama.
typedef DeleteAttempt = Future<bool> Function(int id);

/// Chi toglie una solve dal deposito. Dopo una eliminazione riuscita, e anche
/// se la solve non c'era più, fa rileggere lo storico, così l'elenco non la
/// mostra. Non tocca la revisione aperta: chi elimina dalla revisione la
/// chiude, e chi elimina dallo storico non ne ha una aperta.
final deleteAttemptProvider = Provider<DeleteAttempt>((ref) {
  return (int id) async {
    final repository = await ref.read(userDataRepositoryProvider.future);
    final deleted = await repository.deleteAttempt(id);
    ref.invalidate(attemptSummariesProvider);
    return deleted;
  };
});
