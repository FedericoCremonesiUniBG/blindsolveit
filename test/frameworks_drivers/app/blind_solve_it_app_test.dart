import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/blind_solve_it_app.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

void main() {
  testWidgets('mostra il titolo e il testo provvisorio', (tester) async {
    await tester.pumpWidget(const BlindSolveItApp());

    expect(find.text(AppStrings.appTitle), findsOneWidget);
    expect(find.text(AppStrings.underConstruction), findsOneWidget);
  });
}
