import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Il deposito dei dati dell'utente con un database SQLite, aperto con
/// `UserDatabase.open`. È l'unico punto dell'app che parla al database.
///
/// Le operazioni sui dati si aggiungono con le card che le usano (vedi
/// `IUserDataRepository`). Sul telefono si prova solo la connessione vera; la
/// logica si prova sul computer, con `sqflite_common_ffi`.
class SqfliteUserDataRepository implements IUserDataRepository {
  /// Crea il deposito sul database [_database], già aperto. Lo chiude
  /// [close].
  SqfliteUserDataRepository(this._database);

  final Database _database;

  /// Vero finché il database non è stato chiuso.
  bool get isOpen => _database.isOpen;

  @override
  Future<void> close() async {
    if (_database.isOpen) {
      await _database.close();
    }
  }
}
