import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';
import 'package:blindsolveit/frameworks_drivers/database/user_database.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

// I provider dei dati dell'utente. Aprire il database è un'operazione lenta
// e asincrona, quindi `userDataRepositoryProvider` è un FutureProvider: chi lo
// legge aspetta `.future` oppure guarda lo stato di caricamento.
//
// Come in `cube_providers.dart`, i test sostituiscono un anello della catena
// con una sostituzione: `databaseFactoryProvider` con la fabbrica di
// `sqflite_common_ffi` e `databasePathProvider` con un percorso di prova.

/// La fabbrica di database di `sqflite`, quella che parla al telefono. È
/// l'unico punto dell'app in cui si sceglie.
final databaseFactoryProvider = Provider<DatabaseFactory>(
  (ref) => databaseFactory,
);

/// Il percorso del file di database: il nome dell'app dentro la cartella dei
/// database del telefono.
final databasePathProvider = FutureProvider<String>((ref) async {
  final directory = await ref.watch(databaseFactoryProvider).getDatabasesPath();
  return p.join(directory, UserDatabase.fileName);
});

/// Il deposito dei dati dell'utente. Apre il database la prima volta che lo si
/// legge, lo tiene aperto finché vive il ProviderScope e lo chiude alla fine.
/// Il tipo è l'interfaccia, così chi lo legge non conosce SQLite.
final userDataRepositoryProvider = FutureProvider<IUserDataRepository>((
  ref,
) async {
  final dbFactory = ref.watch(databaseFactoryProvider);
  final path = await ref.watch(databasePathProvider.future);
  final repository = SqfliteUserDataRepository(
    await UserDatabase.open(dbFactory, path),
  );
  ref.onDispose(repository.close);
  return repository;
});
