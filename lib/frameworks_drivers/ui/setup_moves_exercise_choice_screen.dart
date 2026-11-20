import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_screen.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

/// La chiave della scelta di un ambito, per ritrovarla nei test.
ValueKey<String> setupExerciseCategoryKey(ExerciseCategory category) =>
    ValueKey('setup-exercise-category-${category.name}');

/// La scelta di che cosa esercitare: gli spigoli, gli angoli o i soli
/// algoritmi. Ogni scelta apre l'esercizio di quell'ambito.
///
/// La schermata non usa il cubo: l'attività sulle mosse comincia quando si
/// apre l'esercizio, che resta l'unica finché è aperto. Come le altre
/// schermate delle sezioni, non ha barra in basso né collegamenti ad altre
/// sezioni o alla schermata di connessione.
class SetupMovesExerciseChoiceScreen extends StatelessWidget {
  const SetupMovesExerciseChoiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.setupExerciseTitle)),
      body: ScreenBody(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          children: [
            const Text(AppStrings.setupExerciseChoicePrompt),
            const SizedBox(height: AppSpacing.medium),
            for (final category in ExerciseCategory.values)
              Card(
                child: ListTile(
                  key: setupExerciseCategoryKey(category),
                  title: Text(AppStrings.setupExerciseCategory(category)),
                  subtitle: Text(
                    AppStrings.setupExerciseCategoryHint(category),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, category),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Apre l'esercizio dell'[category] sopra la scelta.
  void _open(BuildContext context, ExerciseCategory category) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SetupMovesExerciseScreen(category: category),
      ),
    );
  }
}
