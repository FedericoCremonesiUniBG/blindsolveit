import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

import '../../fixtures/review_attempts.dart';

void main() {
  const presenter = SolveReviewPresenter();

  /// La riga che dice che l'analisi usa le setup moves attuali.
  final line = AppStrings.reviewShareLine(
    AppStrings.reviewShareSetupMoves,
    AppStrings.reviewShareSetupMovesCurrent,
  );

  final normal = reviewSolveText(presenter.review(reviewSaved()));
  final current = reviewSolveText(
    presenter.review(reviewSaved(), currentSetupMoves: defaultSetupMovesData),
  );

  group("reviewSolveText: setup moves dell'analisi", () {
    test('con quelle del tentativo non ha la riga delle setup moves', () {
      expect(normal, isNot(contains(AppStrings.reviewShareSetupMoves)));
    });

    test('con quelle attuali ha la riga che lo dice', () {
      expect(current.split('\n'), contains(line));
    });

    test("la riga sta subito dopo l'orientamento", () {
      final lines = current.split('\n');
      final orientation = lines.indexWhere(
        (text) => text.startsWith('${AppStrings.reviewShareOrientation}: '),
      );

      expect(orientation, isNonNegative);
      expect(lines[orientation + 1], line);
    });

    test('tolta la riga, il resto del testo non cambia', () {
      final others = current.split('\n').where((text) => text != line);

      expect(others.join('\n'), normal);
    });
  });
}
