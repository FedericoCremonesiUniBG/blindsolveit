import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';

/// Il metodo di risoluzione e lo schema di lettere che l'utente usa.
///
/// Oggi dà solo i valori di default: Old Pochmann e Speffz. La scelta
/// dell'utente, salvata nelle preferenze, arriva con il repository locale.
class MethodConfigService {
  /// Crea il servizio. Senza [method] il metodo è Old Pochmann, senza
  /// [scheme] lo schema è Speffz.
  MethodConfigService({Method? method, LetterScheme? scheme})
    : method = method ?? Method.oldPochmann,
      scheme = scheme ?? LetterScheme.speffz;

  /// Il metodo in uso.
  final Method method;

  /// Lo schema di lettere in uso.
  final LetterScheme scheme;
}
