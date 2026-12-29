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
  Future<List<TabEntity>> getAllTabs() async => [
        TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      ];
}

class _FakeKifDao extends KifDao {
  _FakeKifDao(this.kifs);

  final List<KifEntity> kifs;

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => List.of(kifs);

  @override
  Future<void> updateAllKifOrders(List<KifEntity> kifs) async {}
}

KifEntity _kif({
  required int id,
  required int order,
  required String title,
}) {
  return KifEntity(
    id: id,
    tabId: 1,
    kifId: order + 1,
    title: title,
    detail: '',
    kifOrder: order,
    kifPath: '',
    color: 0xFFFFFFFF,
  );
}

List<KifEntity> _kifs() => List.generate(
      40,
      (index) => _kif(
        id: 100 + index,
        order: index,
        title: '棋譜${index + 1}',
      ),
    );

Future<void> _pumpHomePage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: HomePage(
      tabDao: _FakeTabDao(),
      kifDao: _FakeKifDao(_kifs()),
      useGoogleFonts: false,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _enterEditMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  expect(find.text('編集モード'), findsOneWidget);
}

Future<void> _enterSortMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('並び替え'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を並び替え'));
  await tester.pumpAndSettle();
  expect(find.text('並び替えモード'), findsOneWidget);
}

Future<void> _enterDeleteMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('削除'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を削除する'));
  await tester.pumpAndSettle();
  expect(find.text('削除モード'), findsOneWidget);
}

Finder _verticalScrollable() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
}

Future<void> _scrollList(WidgetTester tester) async {
  final scrollable = tester.state<ScrollableState>(_verticalScrollable().first);
  final maxScrollExtent = scrollable.position.maxScrollExtent;
  scrollable.position.jumpTo(
    maxScrollExtent < 600 ? maxScrollExtent : 600,
  );
  await tester.pumpAndSettle();
}

void _expectHeaderStaysWhite(WidgetTester tester) {
  final appBar = tester.widget<AppBar>(find.byType(AppBar));
  expect(appBar.backgroundColor, const Color(0XFFFFFFFF));
  expect(appBar.scrolledUnderElevation, 0);
  expect(appBar.surfaceTintColor, Colors.transparent);

  final appBarMaterial = tester.widget<Material>(
    find
        .descendant(
          of: find.byType(AppBar),
          matching: find.byType(Material),
        )
        .first,
  );
  expect(appBarMaterial.color, const Color(0XFFFFFFFF));
  expect(appBarMaterial.elevation, 0);
  expect(appBarMaterial.surfaceTintColor, Colors.transparent);
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_sort_header_test');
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

  for (final mode in ['通常', '編集', '並び替え', '削除']) {
    testWidgets('$modeモードの詳細リストをスクロールしてもヘッダーが白のまま', (tester) async {
      await _pumpHomePage(tester);

      if (mode == '編集') {
        await _enterEditMode(tester);
      } else if (mode == '並び替え') {
        await _enterSortMode(tester);
      } else if (mode == '削除') {
        await _enterDeleteMode(tester);
      }

      _expectHeaderStaysWhite(tester);

      await _scrollList(tester);

      _expectHeaderStaysWhite(tester);
    });
  }

  testWidgets('並び替えモードのグリッド表示をスクロールしてもヘッダーが白のまま', (tester) async {
    await tester.runAsync(
      () => AppSettings().set('homeViewMode', 'grid'),
    );
    await _pumpHomePage(tester);
    await _enterSortMode(tester);

    _expectHeaderStaysWhite(tester);

    await _scrollList(tester);

    _expectHeaderStaysWhite(tester);
  });
}
