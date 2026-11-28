import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/widgets/delete_selection_badge.dart';

void main() {
  testWidgets('選択件数が1〜999でもバッジの横幅が変わらない', (tester) async {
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
    final threeDigits = await pumpBadge(999);

    expect(oneDigit.width, DeleteSelectionBadge.badgeWidth);
    expect(twoDigits.width, oneDigit.width);
    expect(threeDigits.width, oneDigit.width);
    expect(find.text('999件選択中'), findsOneWidget);
  });
}
