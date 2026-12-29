import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';

class _FakeTabDao extends TabDao {
  @override
  Future<List<TabEntity>> getAllTabs() async => List.generate(
        10,
        (index) => TabEntity(
          id: index + 1,
          title: 'タブ${index + 1}',
          tabOrder: index,
        ),
      );
}

class _FakeKifDao extends KifDao {
  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => [
        KifEntity(
          id: tabId * 10,
          tabId: tabId,
          kifId: 1,
          title: '棋譜$tabId',
          detail: '',
          kifOrder: 0,
          kifPath: '',
          color: 0xFFFFFFFF,
        ),
      ];
}

const String _rightmostTabTitle = 'タブ10';

Future<void> _pumpHomePage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: HomePage(
      tabDao: _FakeTabDao(),
      kifDao: _FakeKifDao(),
      useGoogleFonts: false,
    ),
  ));
  await tester.pumpAndSettle();
}

/// 右端のタブをタブバーの末尾までスクロールさせて選択する。
Future<void> _selectRightmostTab(WidgetTester tester) async {
  await Scrollable.ensureVisible(
    tester.element(find.text(_rightmostTabTitle)),
    alignment: 1.0,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(_rightmostTabTitle));
  await tester.pumpAndSettle();
}

double _tabBarScrollOffset(WidgetTester tester) {
  final scrollable = find
      .descendant(
        of: find.byType(TabBar),
        matching: find.byType(Scrollable),
      )
      .first;
  return tester.state<ScrollableState>(scrollable).position.pixels;
}

void _expectRightmostTabFullyVisible(WidgetTester tester) {
  final tabBarRect = tester.getRect(find.byType(TabBar));
  final tabRect = tester.getRect(find.text(_rightmostTabTitle));

  expect(tabRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
  expect(tabRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_tab_auto_scroll');
    Hive.init(hiveDir.path);
    await Hive.openBox('settings_box');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    await AppSettings().set('homeViewMode', 'list');
    await AppSettings().set('homeHeaderShowEdit', true);
  });

  testWidgets('右端タブを選択して削除モードに入ると選択中タブが見切れない', (tester) async {
    await _pumpHomePage(tester);
    await _selectRightmostTab(tester);

    final offsetBeforeMode = _tabBarScrollOffset(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜を削除する'));
    await tester.pumpAndSettle();

    _expectRightmostTabFullyVisible(tester);
    // チェックボックス分だけ横幅が広がった末尾まで移動している。
    expect(_tabBarScrollOffset(tester), greaterThan(offsetBeforeMode));
  });

  testWidgets('右端タブを選択して編集モードに入っても選択中タブが見切れない', (tester) async {
    await _pumpHomePage(tester);
    await _selectRightmostTab(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    _expectRightmostTabFullyVisible(tester);
  });

  testWidgets('右端タブを選択して並び替えモードに入っても選択中タブが見切れない', (tester) async {
    await _pumpHomePage(tester);
    await _selectRightmostTab(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜を並び替え'));
    await tester.pumpAndSettle();

    _expectRightmostTabFullyVisible(tester);
  });
}
