import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_screen.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

/// La chiave della scelta di un verso, per ritrovarla nei test.
ValueKey<String> associationExerciseDirectionKey(
  AssociationDirection direction,
) => ValueKey('association-exercise-direction-${direction.name}');

/// La scelta del verso dell'esercizio sulle associazioni: dalla coppia di
/// lettere alla parola, oppure dalla parola alla coppia. Ogni scelta apre
/// l'esercizio in quel verso.
///
/// Come le altre schermate delle sezioni non ha barra in basso né
/// collegamenti ad altre sezioni o alla schermata di connessione, e non usa il
/// cubo.
class WordAssociationExerciseChoiceScreen extends StatelessWidget {
  const WordAssociationExerciseChoiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.associationsExerciseTitle)),
      body: ScreenBody(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.medium),
          children: [
            const Text(AppStrings.associationsExerciseChoicePrompt),
            const SizedBox(height: AppSpacing.medium),
            for (final direction in AssociationDirection.values)
              Card(
                child: ListTile(
                  key: associationExerciseDirectionKey(direction),
                  title: Text(
                    AppStrings.associationsExerciseDirection(direction),
                  ),
                  subtitle: Text(
                    AppStrings.associationsExerciseDirectionHint(direction),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, direction),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Apre l'esercizio nel [direction] sopra la scelta.
  void _open(BuildContext context, AssociationDirection direction) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WordAssociationExerciseScreen(direction: direction),
      ),
    );
  }
}
