import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/use_cases/interfaces/i_data_file_codec.dart';

/// Formato di file finto, per i test di chi lo usa: non scrive un vero
/// formato.
///
/// `encode` dà `codificato:` seguito dalla chiave della categoria e ricorda i
/// pacchetti in [encoded]. `decode` dà [decoded] (o lancia [decodeFailure], se
/// c'è) e ricorda le chiamate in [decodeCalls]. Il test può far fallire
/// `encode` con [encodeFailure].
class FakeDataFileCodec implements IDataFileCodec {
  /// I pacchetti che `encode` ha ricevuto, nell'ordine.
  final List<DataPackage> encoded = [];

  /// Le chiamate a `decode`, nell'ordine.
  final List<({DataCategory category, String text})> decodeCalls = [];

  /// Il pacchetto che `decode` dà, se non lancia [decodeFailure].
  DataPackage? decoded;

  /// Se non è null, `decode` lancia questo errore.
  Object? decodeFailure;

  /// Se non è null, `encode` lancia questo errore.
  Object? encodeFailure;

  @override
  String encode(DataPackage package) {
    encoded.add(package);
    final failure = encodeFailure;
    if (failure != null) {
      throw failure;
    }
    return 'codificato:${package.category.key}';
  }

  @override
  DataPackage decode(DataCategory category, String text) {
    decodeCalls.add((category: category, text: text));
    final failure = decodeFailure;
    if (failure != null) {
      throw failure;
    }
    final result = decoded;
    if (result == null) {
      throw StateError('Il test non ha impostato decoded');
    }
    return result;
  }
}
