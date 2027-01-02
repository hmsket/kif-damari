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
    expect(find.text('99件を削除する'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outlined), findsOneWidget);
  });

  testWidgets('タップするとコールバックが呼ばれる', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DeleteSelectionBadge(
              selectedCount: 3,
              useGoogleFonts: false,
              onTap: () => tapped++,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DeleteSelectionBadge));
    await tester.pump();

    expect(tapped, 1);
  });

  testWidgets('左端からアイコンまでの余白は8に戻り、右余白も8のまま', (tester) async {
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

    expect(padding.left, 8);
    expect(padding.right, 8);
  });

  testWidgets('件数バッジは表示時にポンと弾むアニメーションで現れる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DeleteSelectionBadge(
              selectedCount: 1,
              useGoogleFonts: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final scale = tester.widget<ScaleTransition>(
      find.descendant(
        of: find.byType(DeleteSelectionBadge),
        matching: find.byType(ScaleTransition),
      ),
    );
    expect(scale.scale.value, lessThan(1.0));

    await tester.pump(const Duration(milliseconds: 150));
    expect(scale.scale.value, greaterThan(1.0));

    await tester.pumpAndSettle();
    expect(scale.scale.value, closeTo(1.0, 0.001));
  });

  testWidgets('アイコンとテキストの間の余白は現行の8から最小値の0まで小さくなる', (tester) async {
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

    final row = tester.widget<Row>(find.byType(Row));
    final gap = row.children[1] as SizedBox;

    expect(gap.width, 0);
    expect(gap.width, lessThan(8));
  });
}
