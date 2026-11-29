import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/sort_tab_dialog.dart';

List<TabEntity> _tabs({int count = 12}) => [
      for (var i = 0; i < count; i++)
        TabEntity(id: i + 1, title: 'タブ$i', tabOrder: i),
    ];

Future<void> _pumpDialog(WidgetTester tester, {int count = 12}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SortTabsDialogContent(
        currentTabs: _tabs(count: count),
        onRefresh: () {},
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

double _scrollOffset(WidgetTester tester) {
  final scrollable =
      tester.state<ScrollableState>(find.byType(Scrollable).first);
  return scrollable.position.pixels;
}

Finder _numberFinder(String title) {
  final id = int.parse(title.replaceFirst('タブ', '')) + 1;
  return find.byKey(ValueKey('sort-tab-number-$id'));
}

int _orderNumberFor(WidgetTester tester, String title) {
  final number = tester.widget<Text>(_numberFinder(title));
  return int.parse(number.data!);
}

List<String> _visibleOrder(WidgetTester tester, {int count = 12}) {
  final titles = [
    for (var i = 0; i < count; i++)
      if (find.text('タブ$i').evaluate().isNotEmpty) 'タブ$i',
  ];
  titles.sort((a, b) => tester
      .getTopLeft(find.text(a))
      .dy
      .compareTo(tester.getTopLeft(find.text(b)).dy));
  return titles;
}

Future<void> _dragBy(
  WidgetTester tester,
  Offset start,
  Offset delta, {
  int steps = 12,
}) async {
  final gesture = await tester.startGesture(start);
  // 遅延ゼロの認識器がポインタダウン直後にドラッグを確定できるよう待つ。
  await tester.pump(const Duration(milliseconds: 10));
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(start + delta * (i / steps));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('各行の左側に行番号が表示され、並び替え後に新しい順序へ更新される',
      (tester) async {
    await _pumpDialog(tester);

    var visibleOrder = _visibleOrder(tester);
    expect(visibleOrder.length, greaterThan(3));
    for (var i = 0; i < visibleOrder.length; i++) {
      expect(_orderNumberFor(tester, visibleOrder[i]), i + 1);
    }
    expect(_orderNumberFor(tester, 'タブ2'), 3);

    // 行番号は item（カード）の内側ではなく、外側の左に表示されている。
    final listTile = find.ancestor(
      of: find.text('タブ2'),
      matching: find.byType(ListTile),
    );
    final number = _numberFinder('タブ2');
    expect(find.descendant(of: listTile, matching: number), findsNothing);
    expect(
      tester.getCenter(number).dx,
      lessThan(tester.getTopLeft(listTile).dx),
    );

    final handle = find.byIcon(Icons.drag_handle).at(2);
    final start = tester.getCenter(handle);
    final targetY = tester.getCenter(find.text('タブ4')).dy;
    await _dragBy(tester, start, Offset(0, targetY - start.dy));

    // 並び替え後も、各行の番号が現在の表示順（1から）と一致する。
    visibleOrder = _visibleOrder(tester);
    for (var i = 0; i < visibleOrder.length; i++) {
      expect(_orderNumberFor(tester, visibleOrder[i]), i + 1);
    }
    // 掴んだタブの行番号が初期位置（3行目）から移動している。
    expect(_orderNumberFor(tester, 'タブ2'), isNot(3));
  });

  testWidgets('ハンドルの縦ドラッグはリストをスクロールせず並び替えだけを行う',
      (tester) async {
    await _pumpDialog(tester);
    expect(_scrollOffset(tester), 0);

    final handle = find.byIcon(Icons.drag_handle).at(2);
    final start = tester.getCenter(handle);
    final targetY = tester.getCenter(find.text('タブ4')).dy;

    await _dragBy(tester, start, Offset(0, targetY - start.dy));

    // ハンドルからのドラッグではスクロールが発生しない。
    expect(_scrollOffset(tester), 0);
    // 掴んだタブは 1 つ以上下へ移動している（並び替えが発動している）。
    expect(
      tester.getTopLeft(find.text('タブ2')).dy,
      greaterThan(tester.getTopLeft(find.text('タブ3')).dy),
    );
  });

  testWidgets('アイテム本体の縦ドラッグは従来どおりリストをスクロールする',
      (tester) async {
    await _pumpDialog(tester);
    expect(_scrollOffset(tester), 0);

    final start = tester.getCenter(find.text('タブ3'));
    await _dragBy(tester, start, const Offset(0, -150));

    expect(_scrollOffset(tester), greaterThan(0));
  });
}
