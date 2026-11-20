import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';

void main() {
  group('ExerciseLine', () {
    test('due righe uguali per parte e testo sono uguali', () {
      const line = ExerciseLine(part: BlockPart.setup, text: "L'");

      expect(line, const ExerciseLine(part: BlockPart.setup, text: "L'"));
    });

    test('una parte o un testo diversi danno righe diverse', () {
      const line = ExerciseLine(part: BlockPart.setup, text: "L'");

      expect(line, isNot(const ExerciseLine(part: BlockPart.undo, text: "L'")));
      expect(line, isNot(const ExerciseLine(part: BlockPart.setup, text: 'L')));
      expect(line, isNot(const ExerciseLine(text: "L'")));
    });

    test('righe uguali hanno lo stesso hash', () {
      const first = ExerciseLine(part: BlockPart.undo, text: 'L');
      const second = ExerciseLine(part: BlockPart.undo, text: 'L');

      expect(first.hashCode, second.hashCode);
    });

    test('toString dice la parte, o niente se manca', () {
      const divided = ExerciseLine(part: BlockPart.algorithm, text: 'R U');
      const unsplit = ExerciseLine(text: 'R U');

      expect(divided.toString(), 'ExerciseLine(algorithm, R U)');
      expect(unsplit.toString(), 'ExerciseLine(null, R U)');
    });
  });

  group('ExerciseReport', () {
    test('tiene le mosse eseguite, quelle salvate e la convenzione', () {
      const performed = [ExerciseLine(text: 'R U')];
      const saved = [
        [ExerciseLine(part: BlockPart.algorithm, text: 'R U')],
      ];

      const report = ExerciseReport(
        performed: performed,
        saved: saved,
        otherConvention: true,
      );

      expect(report.performed, performed);
      expect(report.saved, saved);
      expect(report.otherConvention, isTrue);
    });
  });
}
