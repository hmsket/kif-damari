import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/sort_tab_dialog.dart';

List<TabEntity> _tabs({int count = 8}) => [
      for (var i = 0; i < count; i++)
        TabEntity(id: i + 1, title: 'タブ$i', tabOrder: i),
    ];

Future<void> _pumpDialog(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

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

/// 指定した地点からドラッグして、掴んだタブが下へ並び替わることを検証する。
Future<void> _expectReorderFrom(
  WidgetTester tester,
  Offset Function(Rect row, Rect icon) startPoint,
) async {
  await _pumpDialog(tester);

  final row = tester.getRect(find.byKey(const ValueKey<int?>(2)));
  final icon = tester.getRect(find.byIcon(Icons.drag_handle).at(1));
  final start = startPoint(row, icon);
  final targetY = tester.getCenter(find.text('タブ4')).dy;

  final gesture = await tester.startGesture(start);
  // 遅延ゼロの認識器がポインタダウン直後にドラッグを確定できるよう待つ。
  await tester.pump(const Duration(milliseconds: 10));
  const steps = 12;
  final delta = Offset(0, targetY - start.dy);
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(start + delta * (i / steps));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();

  // 掴んだタブ1がタブ3より下へ移動している（並び替えが発動している）。
  expect(
    tester.getTopLeft(find.text('タブ1')).dy,
    greaterThan(tester.getTopLeft(find.text('タブ3')).dy),
  );
}

void main() {
  testWidgets('ハンドル領域の左端すぐ右からドラッグして並び替えできる', (tester) async {
    // ハンドルのタップ領域は 8px のパディング込みなので、アイコン左端から
    // 8px 戻った位置がその左端になる。
    await _expectReorderFrom(
      tester,
      (row, icon) => Offset(icon.left - 8 + 1, row.center.dy),
    );
  });

  testWidgets('ハンドル領域の右端寄りからドラッグして並び替えできる', (tester) async {
    await _expectReorderFrom(
      tester,
      (row, icon) => Offset(row.right - 2, row.center.dy),
    );
  });

  testWidgets('ハンドル領域の上寄りからドラッグして並び替えできる', (tester) async {
    await _expectReorderFrom(
      tester,
      (row, icon) => Offset((icon.left - 8 + row.right) / 2, row.top + 2),
    );
  });

  testWidgets('ハンドル領域の下寄りからドラッグして並び替えできる', (tester) async {
    await _expectReorderFrom(
      tester,
      (row, icon) => Offset((icon.left - 8 + row.right) / 2, row.bottom - 2),
    );
  });

  testWidgets('ハンドルより左側（タブ名側）のドラッグでは並び替えない', (tester) async {
    await _pumpDialog(tester);

    final row = tester.getRect(find.byKey(const ValueKey<int?>(2)));
    final icon = tester.getRect(find.byIcon(Icons.drag_handle).at(1));
    final start = Offset(icon.left - 8 - 20, row.center.dy);
    final targetY = tester.getCenter(find.text('タブ4')).dy;

    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 10));
    const steps = 12;
    final delta = Offset(0, targetY - start.dy);
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(start + delta * (i / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    // タブ名側のドラッグでは並び替えは起きず、タブ1はタブ2より上のまま。
    expect(
      tester.getTopLeft(find.text('タブ1')).dy,
      lessThan(tester.getTopLeft(find.text('タブ2')).dy),
    );
  });
}
