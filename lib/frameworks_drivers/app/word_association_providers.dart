import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/word_associations_presenter.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

// I provider della sezione delle associazioni tra coppie di lettere e parole
// (card #76). Vivono solo finché la sezione è aperta (`autoDispose`) e ogni
// apertura rilegge le associazioni dal deposito: la fonte per tutta l'app è il
// deposito, e non una copia in memoria come per le setup moves.

/// Il manager delle associazioni, con quelle salvate già lette. Lo stato è di
/// caricamento finché il database non risponde, e di errore se le
/// associazioni non si leggono (il database non risponde, il dato è
/// rovinato): per riprovare basta invalidare il provider.
final wordAssociationManagerProvider =
    FutureProvider.autoDispose<WordAssociationManager>((ref) async {
      final repository = await ref.watch(userDataRepositoryProvider.future);
      final manager = WordAssociationManager(repository);
      await manager.load();
      return manager;
    });

/// Il presenter della sezione, sopra il manager.
final wordAssociationsPresenterProvider =
    FutureProvider.autoDispose<WordAssociationsPresenter>((ref) async {
      final manager = await ref.watch(wordAssociationManagerProvider.future);
      final presenter = WordAssociationsPresenter(manager);
      ref.onDispose(presenter.dispose);
      return presenter;
    });

/// Il presenter dell'esercizio sulle associazioni nel verso dato. Ogni
/// apertura ne crea uno nuovo, con i contatori a zero, sulle associazioni in
/// uso in quel momento: lo stato è di caricamento finché il manager non ha
/// letto le associazioni e di errore se non si leggono (per riprovare basta
/// invalidare [wordAssociationManagerProvider]).
final wordAssociationExercisePresenterProvider = FutureProvider.autoDispose
    .family<WordAssociationExercisePresenter, AssociationDirection>((
      ref,
      direction,
    ) async {
      final manager = await ref.watch(wordAssociationManagerProvider.future);
      final presenter = WordAssociationExercisePresenter(
        WordAssociationExercise(manager.current, direction: direction),
      );
      ref.onDispose(presenter.dispose);
      return presenter;
    });
