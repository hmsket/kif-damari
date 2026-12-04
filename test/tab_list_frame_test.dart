import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/delete_tabs_dialog.dart';
import 'package:kifdamari/dialogs/sort_tab_dialog.dart';

List<TabEntity> _tabs() => [
      TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      TabEntity(id: 2, title: 'タブB', tabOrder: 1),
      TabEntity(id: 3, title: 'タブC', tabOrder: 2),
    ];

void _setViewSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpSortDialog(WidgetTester tester) async {
  _setViewSize(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SortTabsDialogContent(
        currentTabs: _tabs(),
        onRefresh: () {},
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpDeleteDialog(WidgetTester tester) async {
  _setViewSize(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: DeleteTabsDialogContent(
        tabs: _tabs(),
        onRefresh: () {},
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// 「棋譜を編集」ダイアログの入力欄と同じ枠線か検証する。
void _expectEditDialogBorder(WidgetTester tester, Key frameKey) {
  final container = tester.widget<Container>(find.byKey(frameKey));
  final decoration = container.decoration! as BoxDecoration;

  expect(decoration.borderRadius, BorderRadius.circular(12));
  final border = decoration.border! as Border;
  expect(border.top.color, const Color(0xFFCCCCCC));
  expect(border.top.width, 1.5);
  expect(border.right.color, const Color(0xFFCCCCCC));
  expect(border.right.width, 1.5);
  expect(border.bottom.color, const Color(0xFFCCCCCC));
  expect(border.bottom.width, 1.5);
  expect(border.left.color, const Color(0xFFCCCCCC));
  expect(border.left.width, 1.5);
}

/// ダイアログ本体（内側のパディングを含む領域）のサイズを取得する。
Size _dialogContentSize(WidgetTester tester) {
  final content = find.descendant(
    of: find.byType(Dialog),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Padding &&
          widget.padding == const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
    ),
  );
  expect(content, findsOneWidget);
  return tester.getSize(content);
}

void main() {
  testWidgets('タブを削除ダイアログの外形サイズがタブの並び替えダイアログと一致する', (tester) async {
    await _pumpSortDialog(tester);
    final sortSize = _dialogContentSize(tester);

    await _pumpDeleteDialog(tester);
    final deleteSize = _dialogContentSize(tester);

    expect(deleteSize.width, sortSize.width);
    expect(deleteSize.height, sortSize.height);
  });

  testWidgets('タブの並び替えダイアログのリストに枠が表示される', (tester) async {
    await _pumpSortDialog(tester);

    expect(find.byKey(const ValueKey('sort_tabs_list_frame')), findsOneWidget);
    _expectEditDialogBorder(tester, const ValueKey('sort_tabs_list_frame'));
  });

  testWidgets('タブを削除ダイアログのリストに枠が表示される', (tester) async {
    await _pumpDeleteDialog(tester);

    expect(find.byKey(const ValueKey('delete_tabs_list_frame')), findsOneWidget);
    _expectEditDialogBorder(tester, const ValueKey('delete_tabs_list_frame'));
  });

  testWidgets('全選択チェックボックスがリストの枠の外側・上端の左上に表示される', (tester) async {
    await _pumpDeleteDialog(tester);

    final allCheckbox =
        find.byKey(const ValueKey('delete_all_tabs_checkbox'));
    final listFrame = find.byKey(const ValueKey('delete_tabs_list_frame'));

    expect(allCheckbox, findsOneWidget);
    expect(
      find.descendant(of: listFrame, matching: allCheckbox),
      findsNothing,
    );

    final checkboxRect = tester.getRect(allCheckbox);
    final frameRect = tester.getRect(listFrame);

    // リストの枠より上にあり、左上に寄っている。
    expect(checkboxRect.bottom, lessThanOrEqualTo(frameRect.top));
    expect(checkboxRect.left, lessThan(frameRect.center.dx));
  });
}
