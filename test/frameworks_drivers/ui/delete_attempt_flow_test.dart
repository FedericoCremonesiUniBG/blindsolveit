import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/delete_attempt_flow.dart';

import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

const _confirmKey = ValueKey('delete-confirm');
const _cancelKey = ValueKey('delete-cancel');

/// Una schermata con un pulsante che avvia l'eliminazione della solve [id] e
/// tiene l'esito della prima eliminazione.
class _Harness extends ConsumerWidget {
  const _Harness({required this.id, required this.onDone});

  final int id;
  final ValueChanged<bool> onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () async =>
              onDone(await deleteAttemptAfterConfirm(context, ref, id)),
          child: const Text('Elimina ora'),
        ),
      ),
    );
  }
}

void main() {
  late FakeUserDataRepository repository;
  bool? result;

  setUp(() {
    repository = FakeUserDataRepository()
      ..saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
    result = null;
  });

  Future<void> start(WidgetTester tester, {int id = 1}) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          home: _Harness(id: id, onDone: (done) => result = done),
        ),
      ),
    );
    await tester.tap(find.text('Elimina ora'));
    await tester.pumpAndSettle();
  }

  group('deleteAttemptAfterConfirm', () {
    testWidgets('chiede conferma prima di toccare il deposito', (tester) async {
      await start(tester);

      expect(find.text(AppStrings.deleteConfirmTitle), findsOneWidget);
      expect(find.text(AppStrings.deleteConfirmBody), findsOneWidget);
      expect(find.byKey(_confirmKey), findsOneWidget);
      expect(find.byKey(_cancelKey), findsOneWidget);
      expect(repository.deleteCalls, 0);
      expect(result, isNull);
    });

    testWidgets('annullando non elimina niente e dà falso', (tester) async {
      await start(tester);

      await tester.tap(find.byKey(_cancelKey));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(repository.deleteCalls, 0);
      expect(repository.saved, hasLength(2));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(AppStrings.deleteDone), findsNothing);
    });

    testWidgets('toccando fuori dalla finestra non elimina niente', (
      tester,
    ) async {
      await start(tester);

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(repository.deleteCalls, 0);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('confermando elimina la solve e lo dice', (tester) async {
      await start(tester);

      await tester.tap(find.byKey(_confirmKey));
      await tester.pumpAndSettle();

      expect(result, isTrue);
      expect(repository.deleteCalls, 1);
      expect([for (final item in repository.saved) item.id], [2]);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(AppStrings.deleteDone), findsOneWidget);
    });

    testWidgets('una solve già assente conta come eliminata', (tester) async {
      await start(tester, id: 9);

      await tester.tap(find.byKey(_confirmKey));
      await tester.pumpAndSettle();

      expect(result, isTrue);
      expect(repository.saved, hasLength(2));
      expect(find.text(AppStrings.deleteDone), findsOneWidget);
    });

    testWidgets('se il database dà errore lo dice e dà falso', (tester) async {
      repository.deleteFailure = StateError('database non scrivibile');
      await start(tester);

      await tester.tap(find.byKey(_confirmKey));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(repository.deleteCalls, 1);
      expect(repository.saved, hasLength(2));
      expect(find.text(AppStrings.deleteFailed), findsOneWidget);
      expect(find.text(AppStrings.deleteDone), findsNothing);
    });
  });
}
