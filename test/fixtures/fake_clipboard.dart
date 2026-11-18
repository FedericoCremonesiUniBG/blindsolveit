import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gli appunti finti delle prove: raccolgono i testi che l'app copia, senza
/// toccare quelli veri del sistema.
final class FakeClipboard {
  /// I testi copiati, nell'ordine.
  final List<String> copied = [];

  /// L'ultimo testo copiato, o null se non è stato copiato niente.
  String? get last => copied.isEmpty ? null : copied.last;

  /// Mette questi appunti al posto di quelli del sistema, fino alla fine della
  /// prova.
  void install(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final arguments = call.arguments as Map<Object?, Object?>;
        copied.add(arguments['text']! as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }
}
