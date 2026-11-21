import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';

/// Il formato dei file di esportazione: come i dati di una categoria si
/// scrivono in un testo e come si rileggono.
///
/// Il caso d'uso `DataTransferService` lo usa senza sapere com'è fatto il
/// testo: in produzione lo realizza `JsonDataFileCodec`.
abstract interface class IDataFileCodec {
  /// Il testo del file con i dati di [package].
  String encode(DataPackage package);

  /// I dati di [category] scritti in [text].
  ///
  /// Lancia un [FormatException] se il testo non è un file di esportazione
  /// valido di quella categoria: la categoria sbagliata, un dato mancante o
  /// non leggibile. Un file letto a metà non dà mai dati a metà.
  DataPackage decode(DataCategory category, String text);
}
