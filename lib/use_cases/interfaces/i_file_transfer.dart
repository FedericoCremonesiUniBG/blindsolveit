/// Il passaggio dei file tra l'app e l'esterno: far salvare all'utente un file
/// dove vuole, e farsi dare un file che l'utente sceglie.
///
/// Il presenter lo usa senza sapere come: in produzione lo realizza
/// `PlatformFileTransfer`, con la finestra di salvataggio e il selettore di
/// file del telefono.
abstract interface class IFileTransfer {
  /// Fa salvare all'utente il file di nome [fileName] con il testo [content]:
  /// sul telefono apre la finestra di salvataggio, dove l'utente sceglie la
  /// cartella (per esempio Download) e può cambiare il nome.
  ///
  /// Dà `true` se il file è stato salvato e `false` se l'utente chiude la
  /// finestra senza salvare. Lancia un errore se il file non si può salvare.
  Future<bool> saveTextFile({
    required String fileName,
    required String content,
  });

  /// Fa scegliere un file all'utente e ne dà il testo, o `null` se l'utente
  /// annulla la scelta.
  ///
  /// Lancia un [FormatException] se il file non è un testo valido, e un altro
  /// errore se non si riesce a leggerlo.
  Future<String?> pickTextFile();
}
