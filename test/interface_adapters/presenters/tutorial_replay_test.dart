import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/tutorial_replay.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';

// Il tutorial sulla vista 3D (card #77): un passo alla volta, con le sue
// mosse animate una dopo l'altra. I passi sono quelli veri del ContentService:
// 0 le lettere, 1 il buffer, 2 il setup (1 mossa), 3 lo scambio (T-perm, 14
// mosse), 4 l'annullamento (1 mossa), 5 la seconda lettera (16 mosse), 6 gli
// angoli (34 mosse), 7 gli effetti collaterali (16 mosse), 8 la parità (16
// mosse), 9 l'ultimo angolo (17 mosse).

/// Un passo di tempo, per i ritardi.
Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// Le caselle come testo, per esempio `{U5, L0}`.
Set<String> _cells(TutorialReplay replay) => {
  for (final cell in replay.highlightedCells) cell.toString(),
};

void main() {
  late FakeScene3D scene;
  late TutorialReplay replay;
  late List<TutorialStep> steps;

  setUp(() {
    steps = ContentService().tutorialSteps;
    scene = FakeScene3D();
    replay = TutorialReplay(Cube3DPresenter(scene), steps);
  });

  group('TutorialReplay: inizio', () {
    test('mostra il primo passo, senza mosse', () {
      expect(replay.stepIndex, 0);
      expect(replay.stepCount, 10);
      expect(replay.step, steps.first);
      expect(replay.isFirstStep, isTrue);
      expect(replay.isLastStep, isFalse);
      expect(replay.position, 0);
      expect(replay.length, 0);
      expect(replay.state, steps.first.start);
      expect(scene.calls, ['showState']);
      expect(scene.userState, steps.first.start);
    });

    test("senza mosse non c'è nessuna attesa", () {
      expect(replay.delayBeforeNext, isNull);
      expect(replay.stepForward(), isFalse);
      expect(replay.stepBack(), isFalse);
    });

    test('la velocità parte da 1', () {
      expect(replay.speed, 1);
    });

    test('i passi sono quelli dati e non si modificano', () {
      expect(replay.steps, steps);
      expect(() => replay.steps.clear(), throwsUnsupportedError);
    });
  });

  group('TutorialReplay: i passi', () {
    test("un passo nuovo si mostra dall'inizio, di colpo", () {
      replay.goToStep(2);

      expect(replay.stepIndex, 2);
      expect(replay.step, steps[2]);
      expect(replay.position, 0);
      expect(replay.length, 1);
      expect(replay.state, steps[2].start);
      expect(scene.calls.last, 'showState');
      expect(scene.userState, steps[2].start);
    });

    test('il passo successivo e il precedente', () {
      expect(replay.nextStep(), isTrue);
      expect(replay.stepIndex, 1);
      expect(replay.nextStep(), isTrue);
      expect(replay.stepIndex, 2);
      expect(replay.previousStep(), isTrue);
      expect(replay.stepIndex, 1);
    });

    test("prima del primo e dopo l'ultimo non si va", () {
      expect(replay.previousStep(), isFalse);
      expect(replay.stepIndex, 0);

      replay.goToStep(9);

      expect(replay.isLastStep, isTrue);
      expect(replay.nextStep(), isFalse);
      expect(replay.stepIndex, 9);
    });

    test("un numero fuori dai passi si porta al primo o all'ultimo", () {
      replay.goToStep(99);
      expect(replay.stepIndex, 9);

      replay.goToStep(-4);
      expect(replay.stepIndex, 0);
    });

    test("cambiare passo riporta all'inizio del passo", () {
      replay.goToStep(2);
      replay.stepForward();
      expect(replay.position, 1);

      replay.nextStep();

      expect(replay.position, 0);
      expect(replay.state, steps[3].start);
      expect(scene.userState, steps[3].start);
    });

    test('i passi dal terzo al settimo partono dove finisce il precedente', () {
      for (var i = 2; i <= 6; i++) {
        replay.goToStep(i);
        expect(replay.state, steps[i - 1].end, reason: 'passo $i');
      }
    });
  });

  group('TutorialReplay: le mosse', () {
    test('avanti mostra la mossa successiva con il suo giro', () {
      replay.goToStep(2);

      expect(replay.stepForward(), isTrue);

      expect(replay.position, 1);
      expect(replay.isAtEnd, isTrue);
      expect(replay.state, steps[2].end);
      expect(scene.calls.last, "animateMove L'");
      expect(scene.userState, steps[2].end);
    });

    test('a fine passo avanti non fa niente', () {
      replay.goToStep(2);
      replay.stepForward();
      final calls = scene.calls.length;

      expect(replay.stepForward(), isFalse);

      expect(replay.position, 1);
      expect(scene.calls, hasLength(calls));
    });

    test("indietro annulla l'ultima mossa girandola al contrario", () {
      replay.goToStep(2);
      replay.stepForward();

      expect(replay.stepBack(), isTrue);

      expect(replay.position, 0);
      expect(replay.state, steps[2].start);
      expect(scene.calls.last, 'animateMove L');
      expect(scene.userState, steps[2].start);
    });

    test("all'inizio indietro non fa niente", () {
      replay.goToStep(3);
      final calls = scene.calls.length;

      expect(replay.stepBack(), isFalse);

      expect(replay.position, 0);
      expect(scene.calls, hasLength(calls));
    });

    test('goTo porta il passo a un punto, di colpo', () {
      replay.goToStep(3);

      replay.goTo(5);

      expect(replay.position, 5);
      expect(replay.state, steps[3].start.applyAll(readMoves("R U R' U' R'")));
      expect(scene.calls.last, 'showState');
      expect(scene.userState, replay.state);
    });

    test("goTo fuori dal passo si porta all'inizio o alla fine", () {
      replay.goToStep(3);

      replay.goTo(100);
      expect(replay.position, 14);
      expect(replay.state, steps[3].end);

      replay.goTo(-3);
      expect(replay.position, 0);
      expect(replay.state, steps[3].start);
    });

    test('tutte le mosse di un passo portano allo stato di fine', () {
      replay.goToStep(6);

      while (replay.stepForward()) {}

      expect(replay.position, 34);
      expect(replay.state, steps[6].end);
      expect(replay.state.isSolved, isTrue);
      expect(scene.userState, steps[6].end);
    });

    test("la scena riceve le mosse una dopo l'altra", () {
      replay.goToStep(3);
      scene.calls.clear();

      replay.stepForward();
      replay.stepForward();
      replay.stepForward();

      expect(scene.calls, ['animateMove R', 'animateMove U', "animateMove R'"]);
    });
  });

  group('TutorialReplay: tempi', () {
    test("prima della prima mossa si aspetta l'attesa iniziale", () {
      replay.goToStep(3);

      expect(replay.delayBeforeNext, _ms(500));
    });

    test('tra due mosse si aspetta il ritardo, diviso per la velocità', () {
      replay.goToStep(3);
      replay.stepForward();

      expect(replay.delayBeforeNext, _ms(400));

      replay.speed = 0.5;
      expect(replay.delayBeforeNext, _ms(800));

      replay.speed = 2;
      expect(replay.delayBeforeNext, _ms(200));
    });

    test("a velocità alta l'attesa non scende sotto il minimo", () {
      replay.goToStep(3);
      replay.stepForward();

      replay.speed = 4;

      expect(replay.delayBeforeNext, _ms(150));
    });

    test("a fine passo non c'è nessuna attesa", () {
      replay.goToStep(2);
      replay.stepForward();

      expect(replay.delayBeforeNext, isNull);
    });

    test('i tempi si possono scegliere', () {
      final custom = TutorialReplay(
        Cube3DPresenter(FakeScene3D()),
        steps,
        startDelay: _ms(100),
        moveDelay: _ms(1000),
        minDelay: _ms(300),
        speed: 2,
      )..goToStep(3);

      expect(custom.speed, 2);
      expect(custom.delayBeforeNext, _ms(100));

      custom.stepForward();

      expect(custom.delayBeforeNext, _ms(500));
    });
  });

  group('TutorialReplay: sticker in evidenza', () {
    test('nel primo passo sono i due buffer', () {
      expect(_cells(replay), {'U5', 'L0'});
    });

    test('nel secondo passo sono i buffer e i posti della memo', () {
      replay.goToStep(1);

      // Spigoli: buffer B (U5), posti L (F3) e R (B5). Angoli: buffer E (L0),
      // posti W (D8) e D (U6).
      expect(_cells(replay), {'U5', 'F3', 'B5', 'L0', 'D8', 'U6'});
    });

    test('nel setup è lo sticker della lettera', () {
      replay.goToStep(2);

      expect(_cells(replay), {'F3'});
    });

    test('nel passo degli angoli sono il buffer E e la prima lettera', () {
      replay.goToStep(6);

      expect(_cells(replay), {'L0', 'D8'});
    });

    test('negli effetti collaterali sono due spigoli e due angoli', () {
      replay.goToStep(7);

      // Il buffer degli spigoli e lo sticker della lettera L, poi i sei
      // sticker degli angoli UBR e URF.
      expect(_cells(replay), {'U5', 'F3', 'U2', 'B0', 'R2', 'U8', 'R0', 'F2'});
    });

    test('nella parità sono i pezzi degli effetti fissi', () {
      replay.goToStep(8);

      // Tre sticker per ognuno dei due angoli e due per ognuno dei due
      // spigoli.
      expect(replay.highlightedCells, hasLength(10));
    });

    test("nell'ultimo passo sono due spigoli interi e due sticker", () {
      replay.goToStep(9);

      // Gli spigoli UB e UL interi, il buffer degli angoli e lo sticker della
      // lettera W.
      expect(_cells(replay), {'U1', 'B1', 'U3', 'L1', 'L0', 'D8'});
    });

    test('cambiano con il passo', () {
      final first = _cells(replay);

      replay.nextStep();

      expect(_cells(replay), isNot(first));
    });
  });
}
