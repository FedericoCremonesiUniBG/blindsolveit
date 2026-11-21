import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/use_cases/interfaces/i_data_file_codec.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';
import 'package:blindsolveit/use_cases/user_preferences_service.dart';

/// Un file di esportazione pronto da dare all'utente: il nome e il testo.
final class ExportedFile {
  const ExportedFile({required this.fileName, required this.content});

  /// Il nome del file, con la categoria e la data: per esempio
  /// `blindsolveit_solves_20261121.json`.
  final String fileName;

  /// Il testo del file.
  final String content;

  @override
  bool operator ==(Object other) =>
      other is ExportedFile &&
      other.fileName == fileName &&
      other.content == content;

  @override
  int get hashCode => Object.hash(fileName, content);

  @override
  String toString() => 'ExportedFile($fileName)';
}

/// Com'è andata un'importazione: la categoria, quanti elementi ha messo al
/// loro posto e, per le solve, quante c'erano già.
final class ImportSummary {
  const ImportSummary({
    required this.category,
    required this.count,
    this.duplicates = 0,
  });

  final DataCategory category;

  /// Quanti elementi sono entrati: le solve aggiunte, le coppie di lettere
  /// con la loro parola, 1 per le preferenze e per le setup moves (che si
  /// sostituiscono in blocco).
  final int count;

  /// Quante solve del file c'erano già e non sono state aggiunte; 0 per le
  /// altre categorie.
  final int duplicates;

  @override
  bool operator ==(Object other) =>
      other is ImportSummary &&
      other.category == category &&
      other.count == count &&
      other.duplicates == duplicates;

  @override
  int get hashCode => Object.hash(category, count, duplicates);

  @override
  String toString() => 'ImportSummary(${category.key}, $count, $duplicates)';
}

/// L'esportazione e l'importazione dei dati dell'utente, una categoria alla
/// volta (card #76).
///
/// **Esportare** una categoria dà un file con tutti i suoi dati: le solve
/// dal deposito, le preferenze e le setup moves da ciò che l'app usa adesso
/// (vale quello anche se non fosse stato salvato), le associazioni dal
/// deposito. Non dà nessun file se non c'è niente da esportare: né solve
/// salvate né associazioni compilate.
///
/// **Importare** si fa in due tempi, perché in mezzo l'utente deve poter
/// confermare: [parse] legge il testo del file e dà i dati, o lancia un
/// [FormatException] se il file non è valido (nessun dato cambia); [apply]
/// mette i dati al loro posto. Le solve si aggiungono a quelle che ci sono,
/// senza duplicati, e il resto si sostituisce: ogni categoria è completa o
/// non cambia, perché la scrittura è una sola.
class DataTransferService {
  /// Crea il servizio sul deposito [_repository], con il formato [_codec] e le
  /// preferenze in memoria di [_preferences].
  ///
  /// [now] dà l'istante da cui prende la data del nome del file; senza, è
  /// l'ora del telefono. Si passa nei test, per avere un nome fisso.
  DataTransferService(
    this._repository, {
    required this._codec,
    required this._preferences,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final IUserDataRepository _repository;
  final IDataFileCodec _codec;
  final UserPreferencesService _preferences;
  final DateTime Function() _now;

  /// Il file con i dati di [category], o `null` se non c'è niente da
  /// esportare. Lancia l'errore del deposito se i dati non si leggono.
  Future<ExportedFile?> export(DataCategory category) async {
    final DataPackage package;
    switch (category) {
      case DataCategory.solves:
        final solves = await _repository.loadAllAttempts();
        if (solves.isEmpty) {
          return null;
        }
        package = SolvesPackage(solves);
      case DataCategory.preferences:
        package = PreferencesPackage(_preferences.currentPreferences);
      case DataCategory.setupMoves:
        package = SetupMovesPackage(_preferences.currentSetupMoves);
      case DataCategory.associations:
        final associations = await _repository.loadWordAssociations();
        if (associations.filledCount == 0) {
          return null;
        }
        package = AssociationsPackage(associations);
    }
    return ExportedFile(
      fileName: fileNameFor(category),
      content: _codec.encode(package),
    );
  }

  /// Il nome del file di [category] esportato adesso: `blindsolveit_`, la
  /// chiave della categoria e la data di oggi, per esempio
  /// `blindsolveit_setup_moves_20261121.json`.
  String fileNameFor(DataCategory category) {
    final now = _now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return 'blindsolveit_${category.key}_${now.year}$month$day.json';
  }

  /// I dati di [category] scritti in [text]. Lancia un [FormatException] se il
  /// file non è un'esportazione valida di quella categoria; non cambia mai
  /// niente.
  DataPackage parse(DataCategory category, String text) {
    return _codec.decode(category, text);
  }

  /// Mette i dati di [package] al posto giusto: le solve si aggiungono senza
  /// duplicati, le altre categorie sostituiscono i dati attuali. Lancia
  /// l'errore del deposito se la scrittura fallisce, e allora la categoria non
  /// cambia.
  Future<ImportSummary> apply(DataPackage package) async {
    switch (package) {
      case SolvesPackage(:final solves):
        final added = await _repository.addAttempts(solves);
        return ImportSummary(
          category: DataCategory.solves,
          count: added,
          duplicates: solves.length - added,
        );
      case PreferencesPackage(:final preferences):
        await _preferences.applyPreferences(preferences);
        return const ImportSummary(
          category: DataCategory.preferences,
          count: 1,
        );
      case SetupMovesPackage(:final data):
        await _preferences.applySetupMoves(data);
        return const ImportSummary(category: DataCategory.setupMoves, count: 1);
      case AssociationsPackage(:final associations):
        await _repository.saveWordAssociations(associations);
        return ImportSummary(
          category: DataCategory.associations,
          count: associations.filledCount,
        );
    }
  }
}
