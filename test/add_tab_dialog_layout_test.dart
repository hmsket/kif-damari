import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/dialogs/add_tab_dialog.dart';

void main() {
  testWidgets('タブ追加ダイアログのボタンは左右1:1の幅で並ぶ', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddTabDialogContent(onRefresh: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cancelButton = find.widgetWithText(OutlinedButton, 'キャンセル');
    final addButton = find.widgetWithText(ElevatedButton, '追加');
    expect(cancelButton, findsOneWidget);
    expect(addButton, findsOneWidget);

    final cancelRect = tester.getRect(cancelButton);
    final addRect = tester.getRect(addButton);
    expect(cancelRect.width, moreOrLessEquals(addRect.width, epsilon: 0.01));
    expect(cancelRect.center.dx, lessThan(addRect.center.dx));
    expect(cancelRect.left, lessThan(addRect.left));

    for (final label in ['キャンセル', '追加']) {
      final text = tester.widget<Text>(find.text(label));
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
    }

    // タブ名入力のヒント表示は出さない。
    expect(find.text('タブ名を入力'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, isNull);
  });
}
