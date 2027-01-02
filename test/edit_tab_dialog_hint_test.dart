import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/edit_tab_dialog.dart';

Future<void> _pumpDialog(WidgetTester tester, String title) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: EditTabDialogContent(
          tab: TabEntity(id: 1, title: title, tabOrder: 0),
          onRefresh: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('タブ名編集ダイアログはタブ追加ダイアログと同じ入力・ボタン仕様になる',
      (tester) async {
    await _pumpDialog(tester, '');

    expect(find.text('タブ名を編集'), findsOneWidget);
    expect(find.text('タブ名を入力'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, isNull);

    final cancelButton = find.widgetWithText(TextButton, 'キャンセル');
    final updateButton = find.widgetWithText(ElevatedButton, '更新');
    expect(cancelButton, findsOneWidget);
    expect(updateButton, findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'キャンセル'), findsNothing);

    final cancelRect = tester.getRect(cancelButton);
    final updateRect = tester.getRect(updateButton);
    expect(cancelRect.right, lessThan(updateRect.left));
    expect(cancelRect.center.dy, moreOrLessEquals(updateRect.center.dy, epsilon: 0.5));
    expect(cancelRect.center.dx, lessThan(updateRect.center.dx));

    // 未入力のときは更新ボタンを非活性にする。
    ElevatedButton update() => tester.widget<ElevatedButton>(updateButton);
    expect(update().onPressed, isNull);

    // 空白のみでも非活性のまま。
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(update().onPressed, isNull);

    // 入力すると活性化する。
    await tester.enterText(find.byType(TextField), '新しいタブ');
    await tester.pump();
    expect(update().onPressed, isNotNull);

    // 未入力に戻すと非活性になり、入力エラーも表示しない。
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(update().onPressed, isNull);
    expect(find.text('タブ名を入力してください'), findsNothing);
  });

  testWidgets('既存のタブ名が入力されている場合は更新ボタンが活性になる', (tester) async {
    await _pumpDialog(tester, 'タブA');

    final updateButton = find.widgetWithText(ElevatedButton, '更新');
    expect(
      tester.widget<ElevatedButton>(updateButton).onPressed,
      isNotNull,
    );
  });
}
