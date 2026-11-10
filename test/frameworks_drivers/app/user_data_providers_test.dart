import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

import '../../fixtures/test_database.dart';

void main() {
  group('deposito dei dati dell\'utente', () {
    test(
      'il file ha il nome dell\'app e sta nella cartella dei database',
      () async {
        final dbFactory = testDatabaseFactory();
        final container = ProviderContainer.test(
          overrides: [databaseFactoryProvider.overrideWithValue(dbFactory)],
        );

        final path = await container.read(databasePathProvider.future);

        expect(
          path,
          p.join(await dbFactory.getDatabasesPath(), 'blindsolveit.db'),
        );
      },
    );

    test('si apre il deposito vero sul database indicato', () async {
      final container = ProviderContainer.test(
        overrides: [
          databaseFactoryProvider.overrideWithValue(testDatabaseFactory()),
          databasePathProvider.overrideWith((ref) => inMemoryDatabasePath),
        ],
      );

      final repository = await container.read(
        userDataRepositoryProvider.future,
      );

      expect(repository, isA<IUserDataRepository>());
      expect(repository, isA<SqfliteUserDataRepository>());
      await repository.close();
    });

    test('ogni lettura dà lo stesso deposito', () async {
      final container = ProviderContainer.test(
        overrides: [
          databaseFactoryProvider.overrideWithValue(testDatabaseFactory()),
          databasePathProvider.overrideWith((ref) => inMemoryDatabasePath),
        ],
      );

      final first = await container.read(userDataRepositoryProvider.future);
      final second = await container.read(userDataRepositoryProvider.future);

      expect(second, same(first));
      await first.close();
    });

    test('il file di database nasce quando si legge il deposito', () async {
      final path = newTestDatabasePath();
      final container = ProviderContainer.test(
        overrides: [
          databaseFactoryProvider.overrideWithValue(testDatabaseFactory()),
          databasePathProvider.overrideWith((ref) => path),
        ],
      );
      expect(File(path).existsSync(), isFalse);

      final repository = await container.read(
        userDataRepositoryProvider.future,
      );

      expect(File(path).existsSync(), isTrue);
      await repository.close();
    });
  });
}
