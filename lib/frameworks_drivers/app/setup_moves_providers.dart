import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_presenter.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

// I provider della sezione delle setup moves e degli algoritmi (card #75).
// Vivono solo finché la sezione è aperta (`autoDispose`); le mosse in uso e il
// loro salvataggio sono di tutta l'app e stanno in `attempt_providers.dart`.

/// L'editor delle setup moves e degli algoritmi: cambia le mosse in uso
/// ([setupMovesPreferenceProvider]) e le salva con il servizio delle
/// preferenze, che apre il database la prima volta che serve.
final setupMovesEditorProvider = Provider.autoDispose<SetupMovesEditor>((ref) {
  return SetupMovesEditor(
    ref.watch(setupMovesPreferenceProvider),
    persist: () async {
      final service = await ref.read(userPreferencesServiceProvider.future);
      await service.saveSetupMoves();
    },
  );
});

/// Il presenter della sezione, sopra l'editor.
final setupMovesPresenterProvider = Provider.autoDispose<SetupMovesPresenter>((
  ref,
) {
  final presenter = SetupMovesPresenter(ref.watch(setupMovesEditorProvider));
  ref.onDispose(presenter.dispose);
  return presenter;
});

/// L'esercizio sulle mosse di un ambito (spigoli, angoli o soli algoritmi).
/// Ogni apertura ne crea uno nuovo, con i contatori a zero, sulle mosse in uso
/// in quel momento e sull'orientamento scelto per i tentativi: ascolta le
/// mosse del cubo connesso e, a schermata chiusa, smette.
final setupMovesExerciseProvider = Provider.autoDispose
    .family<SetupMovesExercise, ExerciseCategory>((ref, category) {
      final preference = ref.watch(setupMovesPreferenceProvider);
      final exercise = SetupMovesExercise(
        ref.watch(connectionManagerProvider),
        () => preference.current,
        category: category,
        initialOrientation: ref.watch(orientationPreferenceProvider).current,
      );
      ref.onDispose(exercise.dispose);
      return exercise;
    });

/// Il presenter dell'esercizio di un ambito, sopra l'esercizio.
final setupMovesExercisePresenterProvider = Provider.autoDispose
    .family<SetupMovesExercisePresenter, ExerciseCategory>((ref, category) {
      final presenter = SetupMovesExercisePresenter(
        ref.watch(setupMovesExerciseProvider(category)),
      );
      ref.onDispose(presenter.dispose);
      return presenter;
    });
