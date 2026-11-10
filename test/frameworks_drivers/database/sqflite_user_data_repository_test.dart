import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

import '../../fixtures/test_database.dart';

void main() {
  group('SqfliteUserDataRepository', () {
    test('è aperto finché non si chiude', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      expect(repository.isOpen, isTrue);
    });

    test('close chiude il database', () async {
      final database = await openTestDatabase();
      final repository = SqfliteUserDataRepository(database);

      await repository.close();

      expect(repository.isOpen, isFalse);
      expect(database.isOpen, isFalse);
    });

    test('si può chiudere più volte', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      await repository.close();
      await repository.close();

      expect(repository.isOpen, isFalse);
    });

    test('realizza l\'interfaccia dei casi d\'uso', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      expect(repository, isA<IUserDataRepository>());
    });
  });
}
