import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/screen_body.dart';

const _content = Key('content');

void main() {
  /// Il contenuto che riempie tutto lo spazio che ScreenBody gli lascia, con
  /// una zona di sistema in basso alta [bottomInset] pixel.
  Widget body({double bottomInset = 0}) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(padding: EdgeInsets.only(bottom: bottomInset)),
        child: const ScreenBody(child: SizedBox.expand(key: _content)),
      ),
    );
  }

  /// Mostra il corpo su uno schermo largo [width] e alto 600.
  Future<void> show(
    WidgetTester tester, {
    required double width,
    double bottomInset = 0,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(body(bottomInset: bottomInset));
  }

  group('ScreenBody', () {
    testWidgets('su uno schermo largo il contenuto sta al centro', (
      tester,
    ) async {
      await show(tester, width: 1000);

      // Il contenuto è largo 480 e, centrato in 1000, parte a 260.
      expect(
        tester.getRect(find.byKey(_content)),
        const Rect.fromLTWH(260, 0, 480, 600),
      );
    });

    testWidgets('su uno schermo stretto il contenuto lo riempie', (
      tester,
    ) async {
      await show(tester, width: 320);

      expect(
        tester.getRect(find.byKey(_content)),
        const Rect.fromLTWH(0, 0, 320, 600),
      );
    });

    testWidgets('lascia libera la zona di sistema in basso', (tester) async {
      await show(tester, width: 400, bottomInset: 24);

      expect(
        tester.getRect(find.byKey(_content)),
        const Rect.fromLTWH(0, 0, 400, 576),
      );
    });
  });
}
