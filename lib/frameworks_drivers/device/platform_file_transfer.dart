import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'package:blindsolveit/use_cases/interfaces/i_file_transfer.dart';

/// Il passaggio dei file con il telefono: la finestra di salvataggio di
/// Android per far salvare un file all'utente e il selettore di file per
/// farsene dare uno, entrambi di `file_picker`.
///
/// È l'unico punto dell'app che conosce il pacchetto, come
/// `WakelockPlusScreenWakeLock` lo è per il blocco dello schermo. Non ha
/// logica da provare sul computer: il pacchetto parla con il telefono
/// attraverso un canale che nei test non c'è, e si prova sullo S24.
class PlatformFileTransfer implements IFileTransfer {
  const PlatformFileTransfer();

  /// Il tipo dei file di esportazione: sono testi JSON.
  static const String _mimeType = 'application/json';

  @override
  Future<bool> saveTextFile({
    required String fileName,
    required String content,
  }) async {
    // Il file si dà dalla memoria, senza scriverlo prima in una cartella: la
    // finestra di sistema lo scrive dove l'utente sceglie e dà l'indirizzo del
    // file salvato, o `null` se l'utente la chiude senza salvare.
    final location = await FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
      mimeType: _mimeType,
    );
    return location != null;
  }

  @override
  Future<String?> pickTextFile() async {
    // Nessun filtro sull'estensione: alcune app (Drive, la posta) danno ai file
    // un tipo diverso da JSON e il selettore li mostrerebbe spenti. Un file
    // che non va si riconosce comunque, leggendolo.
    final file = await FilePicker.pickFile();
    if (file == null) {
      return null;
    }
    return utf8.decode(await file.readAsBytes());
  }
}
