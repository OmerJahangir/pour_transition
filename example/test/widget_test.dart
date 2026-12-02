import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pour_transition_example/main.dart';

void main() {
  testWidgets('tapping a swatch pours in its detail screen', (tester) async {
    await tester.pumpWidget(const PourExampleApp());
    await tester.tap(find.text('Paprika'));
    await tester.pumpAndSettle();
    expect(find.text('#E4572E   ·   rgb(228, 87, 46)'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Lead with a tint'), findsOneWidget);
  });

  testWidgets('reduce motion toggle still navigates', (tester) async {
    await tester.pumpWidget(const PourExampleApp());
    await tester.tap(find.text('Reduce motion'));
    await tester.pump();
    await tester.tap(find.text('Jade'));
    await tester.pumpAndSettle();
    expect(find.text('Tints'), findsOneWidget);
  });
}
