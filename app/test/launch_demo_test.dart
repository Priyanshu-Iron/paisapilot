import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisapilot/launch_demo.dart';

void main() {
  testWidgets('the demo starts from its bundled files and gives a plan without a gateway', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(392, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(launch);
    await tester.pumpAndSettle();
    expect(find.text('₹1,788'), findsOneWidget);
    expect(find.text('₹200 potential savings'), findsOneWidget);
    expect(find.textContaining('if you go 4 times again'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 separate days'), findsOneWidget);
    expect(find.text('Amaltas Kitchen: 1 day so far'), findsOneWidget);

    await tester.tap(find.text('Ways to spend less'));
    await tester.pumpAndSettle();
    for (final choice in ['Online shopping', 'Offers are tempting', 'Least effort']) {
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
    }
    expect(find.text('Built-in guide'), findsOneWidget);
    expect(find.text('1. Set a cap before you start'), findsOneWidget);
    expect(find.text('Ask Sarvam 105B'), findsNothing);
    expect(find.text('Sarvam isn’t connected in this version.'), findsOneWidget);
  });
}
