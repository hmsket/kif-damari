import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/sort_tab_dialog.dart';

List<TabEntity> _tabs() => [
      TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      TabEntity(id: 2, title: 'タブB', tabOrder: 1),
      TabEntity(id: 3, title: 'タブC', tabOrder: 2),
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

Color _rowColor(WidgetTester tester, int tabId) {
  final container = tester
      .widgetList<Container>(find.byType(Container))
      .firstWhere((c) => c.key is ValueKey && (c.key as ValueKey).value == tabId);
  return container.color!;
}

void main() {
  testWidgets('並び替えダイアログの行背景がグレー2色で交互になる', (tester) async {
    await _pumpDialog(tester);

    final first = _rowColor(tester, 1);
    final second = _rowColor(tester, 2);
    final third = _rowColor(tester, 3);

    // 隣り合う行は異なる色、1行飛ばした行は同じ色になる。
    expect(first, isNot(equals(second)));
    expect(second, isNot(equals(third)));
    expect(first, equals(third));

    // どちらも白ではなく、淡いグレーである。
    expect(first, isNot(equals(Colors.white)));
    expect(second, isNot(equals(Colors.white)));
  });
}
