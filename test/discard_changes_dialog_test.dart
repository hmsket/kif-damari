import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/dialogs/discard_changes_dialog.dart';

Future<DiscardChangesAction?> _openAndTap(
  WidgetTester tester,
  String label,
) async {
  DiscardChangesAction? result;

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showDiscardChangesDialog(context);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  await tester.tap(find.text(label));
  await tester.pumpAndSettle();

  return result;
}

void main() {
  testWidgets('ボタンが指定の順序で縦に並ぶ', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DiscardChangesDialogContent(),
        ),
      ),
    );

    final continueTop = tester.getTopLeft(find.text('まだ編集する')).dy;
    final discardTop = tester.getTopLeft(find.text('破棄して閉じる')).dy;
    final saveTop = tester.getTopLeft(find.text('保存して閉じる')).dy;

    expect(continueTop, lessThan(discardTop));
    expect(discardTop, lessThan(saveTop));
  });

  testWidgets('まだ編集するを選ぶと continueEditing を返す', (tester) async {
    final result = await _openAndTap(tester, 'まだ編集する');

    expect(result, DiscardChangesAction.continueEditing);
  });

  testWidgets('破棄して閉じるを選ぶと discard を返す', (tester) async {
    final result = await _openAndTap(tester, '破棄して閉じる');

    expect(result, DiscardChangesAction.discard);
  });

  testWidgets('保存して閉じるを選ぶと save を返す', (tester) async {
    final result = await _openAndTap(tester, '保存して閉じる');

    expect(result, DiscardChangesAction.save);
  });
}
