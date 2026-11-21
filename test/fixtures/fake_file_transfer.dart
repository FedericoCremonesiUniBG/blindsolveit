import 'dart:async';

import 'package:blindsolveit/use_cases/interfaces/i_file_transfer.dart';

/// Passaggio di file finto, per i test di chi lo usa: non apre nessuna
/// finestra del telefono.
///
/// Un file salvato dall'utente finisce in [savedFiles]. Il testo che l'utente
/// "sceglie" è [pickResult] (`null` vale: l'utente annulla). Con
/// [userCancelsSave] l'utente chiude la finestra del salvataggio senza
/// salvare. Il test può far fallire il salvataggio con [saveFailure] e la
/// scelta con [pickFailure], e tenerli in attesa con [saveGate] e [pickGate].
/// [saveCalls] e [pickCalls] contano le chiamate, anche quelle con errore.
class FakeFileTransfer implements IFileTransfer {
  /// I file salvati dall'utente, nell'ordine.
  final List<({String fileName, String content})> savedFiles = [];

  /// Il testo che la scelta del file dà; `null` se l'utente annulla.
  String? pickResult;

  /// Se vero, l'utente chiude la finestra del salvataggio senza salvare:
  /// `saveTextFile` dà `false` e non aggiunge nessun file a [savedFiles].
  bool userCancelsSave = false;

  /// Se non è null, `saveTextFile` lancia questo errore (dopo l'attesa di
  /// [saveGate], se c'è).
  Object? saveFailure;

  /// Se non è null, `pickTextFile` lancia questo errore (dopo l'attesa di
  /// [pickGate], se c'è).
  Object? pickFailure;

  /// Se non è null, `saveTextFile` aspetta che il test lo completi.
  Completer<void>? saveGate;

  /// Se non è null, `pickTextFile` aspetta che il test lo completi.
  Completer<void>? pickGate;

  /// Quante volte è stato chiamato `saveTextFile`, anche con errore.
  int saveCalls = 0;

  /// Quante volte è stato chiamato `pickTextFile`, anche con errore.
  int pickCalls = 0;

  @override
  Future<bool> saveTextFile({
    required String fileName,
    required String content,
  }) async {
    saveCalls++;
    final gate = saveGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = saveFailure;
    if (failure != null) {
      throw failure;
    }
    if (userCancelsSave) {
      return false;
    }
    savedFiles.add((fileName: fileName, content: content));
    return true;
  }

  @override
  Future<String?> pickTextFile() async {
    pickCalls++;
    final gate = pickGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = pickFailure;
    if (failure != null) {
      throw failure;
    }
    return pickResult;
  }
}
