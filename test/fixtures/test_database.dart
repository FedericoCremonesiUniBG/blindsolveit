import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:blindsolveit/frameworks_drivers/database/user_database.dart';

/// La fabbrica di database con cui i test provano sul computer il codice
/// scritto per `sqflite`.
///
/// `sqflite` parla con il telefono attraverso un canale che sul computer non
/// c'è. `sqflite_common_ffi` offre la stessa interfaccia sopra una copia di
/// SQLite per il computer: il codice dell'app non cambia, i test gli passano
/// questa fabbrica al posto di quella del telefono.
DatabaseFactory testDatabaseFactory() {
  sqfliteFfiInit();
  return databaseFactoryFfi;
}

/// Il percorso di un file di database in una cartella nuova, che alla fine del
/// test viene cancellata.
///
/// Serve ai test che chiudono il database e lo riaprono: un database in
/// memoria sparisce con la chiusura.
String newTestDatabasePath() {
  final directory = Directory.systemTemp.createTempSync('blindsolveit_db_');
  addTearDown(() {
    try {
      directory.deleteSync(recursive: true);
    } on FileSystemException {
      // Su Windows un file ancora aperto non si cancella: la cartella
      // temporanea resta e il sistema la ripulisce.
    }
  });
  return p.join(directory.path, 'prova.db');
}

/// Apre il database dell'utente con [UserDatabase.open], in memoria oppure sul
/// file [path], e lo chiude alla fine del test.
///
/// Con [migrations] si provano passi diversi da quelli dell'app.
Future<Database> openTestDatabase({
  String? path,
  List<UserDatabaseMigration>? migrations,
}) async {
  final database = await UserDatabase.open(
    testDatabaseFactory(),
    path ?? inMemoryDatabasePath,
    migrations: migrations,
  );
  addTearDown(() async {
    if (database.isOpen) {
      await database.close();
    }
  });
  return database;
}
