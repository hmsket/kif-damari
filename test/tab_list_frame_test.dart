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

/// 行（ゼブラ）が枠と同じ半径の角丸でクリップされているか検証する。
///
/// 先頭行と末尾行の両方が同じクリップの内側にあることで、枠の4角で
/// 行の背景がはみ出さないことを確認する。
void _expectRowsClippedWithFrameRadius(
  WidgetTester tester,
  Key frameKey,
  List<Key> rowKeys,
) {
  final frame = tester.widget<Container>(find.byKey(frameKey));
  final frameDecoration = frame.decoration! as BoxDecoration;
  final frameRadius = frameDecoration.borderRadius! as BorderRadius;

  for (final rowKey in rowKeys) {
    final row = find.byKey(rowKey);
    expect(row, findsOneWidget, reason: '$rowKey の行が見つからない');

    final roundedClip = find.ancestor(
      of: row,
      matching: find.byWidgetPredicate(
        (widget) => widget is ClipRRect && widget.borderRadius == frameRadius,
      ),
    );
    expect(
      roundedClip,
      findsWidgets,
      reason: '$rowKey の行が枠と同じ角丸でクリップされていない',
    );
  }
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

void main() {
  testWidgets('タブの並び替えダイアログのリストに枠が表示される', (tester) async {
    await _pumpSortDialog(tester);

    expect(find.byKey(const ValueKey('sort_tabs_list_frame')), findsOneWidget);
    _expectEditDialogBorder(tester, const ValueKey('sort_tabs_list_frame'));
  });

  testWidgets('タブの並び替えダイアログの行が枠と同じ角丸でクリップされる', (tester) async {
    await _pumpSortDialog(tester);

    _expectRowsClippedWithFrameRadius(
      tester,
      const ValueKey('sort_tabs_list_frame'),
      const [ValueKey(1), ValueKey(3)],
    );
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

  testWidgets('タブを削除ダイアログの行が枠と同じ角丸でクリップされる', (tester) async {
    await _pumpDeleteDialog(tester);

    _expectRowsClippedWithFrameRadius(
      tester,
      const ValueKey('delete_tabs_list_frame'),
      const [
        ValueKey('delete_tab_row_1'),
        ValueKey('delete_tab_row_3'),
      ],
    );
  });
}
