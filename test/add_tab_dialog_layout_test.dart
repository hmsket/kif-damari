import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/dialogs/add_tab_dialog.dart';

void main() {
  testWidgets('タブ追加ダイアログのボタンは横一列・右寄せでキャンセルは枠なし', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddTabDialogContent(onRefresh: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cancelButton = find.widgetWithText(TextButton, 'キャンセル');
    final addButton = find.widgetWithText(ElevatedButton, '追加');
    expect(cancelButton, findsOneWidget);
    expect(addButton, findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'キャンセル'), findsNothing);

    final cancelRect = tester.getRect(cancelButton);
    final addRect = tester.getRect(addButton);
    expect(cancelRect.right, lessThan(addRect.left));
    expect(cancelRect.center.dy, moreOrLessEquals(addRect.center.dy, epsilon: 0.5));
    expect(cancelRect.center.dx, lessThan(addRect.center.dx));

    // タブ名入力のヒント表示は出さない。
    expect(find.text('タブ名を入力'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, isNull);

    // 未入力のときは追加ボタンを非活性にする。
    ElevatedButton add() => tester.widget<ElevatedButton>(addButton);
    expect(add().onPressed, isNull);

    // 空白のみでも非活性のまま。
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(add().onPressed, isNull);

    // 入力すると活性化する。
    await tester.enterText(find.byType(TextField), '新しいタブ');
    await tester.pump();
    expect(add().onPressed, isNotNull);

    // 未入力に戻すと非活性になり、入力エラーも表示しない。
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(add().onPressed, isNull);
    expect(find.text('タブ名を入力してください'), findsNothing);
  });
}
