import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/widgets/delete_selection_badge.dart';

void main() {
  testWidgets('選択件数が1〜99でもバッジの横幅が変わらない', (tester) async {
    Future<Size> pumpBadge(int count) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: DeleteSelectionBadge(
                selectedCount: count,
                useGoogleFonts: false,
              ),
            ),
          ),
        ),
      );
      return tester.getSize(find.byType(DeleteSelectionBadge));
    }

    final oneDigit = await pumpBadge(1);
    final twoDigits = await pumpBadge(12);
    final maxTwoDigits = await pumpBadge(99);

    expect(oneDigit.width, DeleteSelectionBadge.badgeWidth);
    expect(twoDigits.width, oneDigit.width);
    expect(maxTwoDigits.width, oneDigit.width);
    expect(find.text('99件選択中'), findsOneWidget);
  });

  testWidgets('左の内側余白は右より小さく、右余白は8のまま', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: DeleteSelectionBadge(
              selectedCount: 99,
              useGoogleFonts: false,
            ),
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(DeleteSelectionBadge),
        matching: find.byType(Container),
      ),
    );
    final padding = container.padding! as EdgeInsets;

    expect(padding.right, 8);
    expect(padding.left, lessThan(padding.right));
  });
}
