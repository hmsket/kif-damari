import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/widgets/delete_guide_badge.dart';

void main() {
  testWidgets('削除ガイドバッジは淡い黄色の角丸バッジで文言を1行表示する', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DeleteGuideBadge(useGoogleFonts: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('削除したい棋譜を選択'), findsOneWidget);
    expect(find.text(DeleteGuideBadge.message), findsOneWidget);
    expect(find.byIcon(Icons.touch_app_outlined), findsOneWidget);

    final badge = tester.widget<Container>(
      find.descendant(
        of: find.byType(DeleteGuideBadge),
        matching: find.byType(Container),
      ),
    );
    final decoration = badge.decoration! as BoxDecoration;
    expect(decoration.color, DeleteGuideBadge.backgroundColor);
    expect(decoration.color, Colors.yellow.shade50);
    expect(decoration.borderRadius, BorderRadius.circular(24));

    final text = tester.widget<Text>(find.text(DeleteGuideBadge.message));
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);

    final badgeRect = tester.getRect(find.byType(DeleteGuideBadge));
    final textRect = tester.getRect(find.text(DeleteGuideBadge.message));
    expect(badgeRect.width, DeleteGuideBadge.badgeWidth);
    expect(badgeRect.right - textRect.right, closeTo(4, 1.5));
  });
}
