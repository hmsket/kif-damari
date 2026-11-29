import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';

KifEntity _kif() {
  return KifEntity(
    id: 1,
    tabId: 1,
    kifId: 1,
    title: 'テスト棋譜',
    detail: '先手/後手',
    kifOrder: 1,
    kifPath: '/app/Kifdamari/1000.kif',
    color: 0xFFFFFFFF,
  );
}

void main() {
  setUpAll(() async {
    Hive.init(
      Directory.systemTemp.createTempSync('kifdamari_long_press_test').path,
    );
    await Hive.openBox('settings_box');
  });

  Future<void> pumpItem(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: child),
      ),
    );
    await tester.pump();
  }

  Future<void> longPressAndCheckNoSheet(
    WidgetTester tester,
    Finder finder,
  ) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));

    expect(find.text('棋譜の詳細'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);

    await gesture.cancel();
    await tester.pumpAndSettle();
  }

  testWidgets('通常モードの詳細リストカードを長押ししても詳細ボトムシートが出ない', (tester) async {
    await pumpItem(
      tester,
      KifListItem(
        kif: _kif(),
        mode: AppMode.normal,
        onRefresh: () {},
      ),
    );

    await longPressAndCheckNoSheet(tester, find.byType(KifListItem));
  });

  testWidgets('通常モードのグリッドカードを長押ししても詳細ボトムシートが出ない', (tester) async {
    await pumpItem(
      tester,
      KifGridItem(
        kif: _kif(),
        mode: AppMode.normal,
        onRefresh: () {},
      ),
    );

    await longPressAndCheckNoSheet(tester, find.byType(KifGridItem));
  });
}
