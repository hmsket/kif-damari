import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/delete_tabs_dialog.dart';
import 'package:kifdamari/dialogs/sort_tab_dialog.dart';

List<TabEntity> _tabs({int count = 12}) => [
      for (var i = 0; i < count; i++)
        TabEntity(id: i + 1, title: 'タブ$i', tabOrder: i),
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

/// スクロールバー本体の描画を、周囲のリスト描画と切り離して検証するために
/// [Scrollbar] が使う [ScrollbarPainter] を取り出す。
ScrollbarPainter _scrollbarPainter(WidgetTester tester) {
  final customPaint = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .firstWhere((widget) => widget.foregroundPainter is ScrollbarPainter);
  return customPaint.foregroundPainter! as ScrollbarPainter;
}

/// スクロールバーが実際にバーを描画していることを確認する。
void _expectScrollbarShown(WidgetTester tester) {
  final painter = _scrollbarPainter(tester);
  final size = tester.getSize(find.byType(Scrollbar));
  expect((Canvas canvas) => painter.paint(canvas, size), paints..rect());
}

/// スクロールバーが何も描画していないことを確認する。
void _expectScrollbarHidden(WidgetTester tester) {
  final painter = _scrollbarPainter(tester);
  final size = tester.getSize(find.byType(Scrollbar));
  expect((Canvas canvas) => painter.paint(canvas, size), paintsNothing);
}

/// リスト上でスクロール操作を始め、指を離さずに返す。
Future<TestGesture> _startScrolling(WidgetTester tester, Finder item) async {
  final gesture = await tester.startGesture(tester.getCenter(item));
  await tester.pump();
  for (var i = 0; i < 4; i++) {
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 40));
  }
  return gesture;
}

/// 指を離してスクロールを止め、フェードアウトが完了するまで待つ。
Future<void> _finishScrolling(
  WidgetTester tester,
  TestGesture gesture,
) async {
  await gesture.up();
  await tester.pumpAndSettle();
  // 停止後は timeToFade（600ms）を過ぎてからフェードアウトが始まる。
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('タブの並び替えダイアログはスクロール中だけバーを表示する',
      (tester) async {
    await _pumpSortDialog(tester);
    _expectScrollbarHidden(tester);

    final gesture = await _startScrolling(tester, find.text('タブ3'));
    _expectScrollbarShown(tester);

    await _finishScrolling(tester, gesture);
    _expectScrollbarHidden(tester);
  });

  testWidgets('タブを削除ダイアログはスクロール中だけバーを表示する',
      (tester) async {
    await _pumpDeleteDialog(tester);
    _expectScrollbarHidden(tester);

    final gesture = await _startScrolling(tester, find.text('タブ3'));
    _expectScrollbarShown(tester);

    await _finishScrolling(tester, gesture);
    _expectScrollbarHidden(tester);
  });
}
