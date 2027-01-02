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
    expect(badgeRect.right - textRect.right, closeTo(2, 1.5));
  });

  testWidgets('削除ガイドバッジは表示時にポンと弾むアニメーションで現れる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DeleteGuideBadge(useGoogleFonts: false),
          ),
        ),
      ),
    );
    await tester.pump();

    final scale = tester.widget<ScaleTransition>(
      find.descendant(
        of: find.byType(DeleteGuideBadge),
        matching: find.byType(ScaleTransition),
      ),
    );
    expect(scale.scale.value, lessThan(1.0));

    await tester.pump(const Duration(milliseconds: 150));
    expect(scale.scale.value, greaterThan(1.0));

    await tester.pumpAndSettle();
    expect(scale.scale.value, closeTo(1.0, 0.001));
  });
}
