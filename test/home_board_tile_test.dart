import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/delete_selection_badge.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';
import 'package:kifdamari/widgets/kif_list_widget.dart';
import 'package:kifdamari/widgets/kif_tile_style.dart';

class _FakeTabDao extends TabDao {
  _FakeTabDao(this.tabs);

  final List<TabEntity> tabs;

  @override
  Future<List<TabEntity>> getAllTabs() async => List.of(tabs);
}

class _FakeKifDao extends KifDao {
  _FakeKifDao(this.kifsByTab);

  final Map<int, List<KifEntity>> kifsByTab;
  final List<int> deletedIds = [];

  @override
  Future<List<KifEntity>> getAllKifs() async => [
        for (final kifs in kifsByTab.values) ...kifs,
      ];

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async =>
      List.of(kifsByTab[tabId] ?? const <KifEntity>[]);

  @override
  Future<void> deleteKifs(List<int> ids) async {
    deletedIds.addAll(ids);
    for (final kifs in kifsByTab.values) {
      kifs.removeWhere((kif) => ids.contains(kif.id));
    }
  }

  @override
  Future<void> updateAllKifOrders(List<KifEntity> kifs) async {}
}

List<TabEntity> _tabs() => [
      TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      TabEntity(id: 2, title: 'タブB', tabOrder: 1),
    ];

KifEntity _kif({
  required int id,
  required int tabId,
  required int order,
  required String title,
  String? detail,
}) {
  return KifEntity(
    id: id,
    tabId: tabId,
    kifId: order + 1,
    title: title,
    detail: detail ?? '',
    kifOrder: order,
    kifPath: '',
    color: 0xFFFFFFFF,
  );
}

Map<int, List<KifEntity>> _kifs() => {
      1: [
        _kif(id: 11, tabId: 1, order: 0, title: 'geo one', detail: '詳細1'),
        _kif(id: 12, tabId: 1, order: 1, title: 'geo two', detail: '詳細2'),
      ],
      2: [
        _kif(id: 21, tabId: 2, order: 0, title: 'geo three'),
      ],
    };

Future<void> _pumpHomePage(
  WidgetTester tester, {
  _FakeKifDao? kifDao,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: HomePage(
      tabDao: _FakeTabDao(_tabs()),
      kifDao: kifDao ?? _FakeKifDao(_kifs()),
      useGoogleFonts: false,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _enterDeleteMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('削除'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を削除する'));
  await tester.pumpAndSettle();
}

Future<void> _enterSortMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('並び替え'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を並び替え'));
  await tester.pumpAndSettle();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_board_tile_test');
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
    await AppSettings().set('homeViewMode', 'grid');
    await AppSettings().set('homeHeaderShowEdit', false);
    await AppSettings().set('homeHeaderShowSort', false);
    await AppSettings().set('homeHeaderShowDelete', false);
  });

  testWidgets('ヘッダーは白地で ≡ / ＋ / 検索 / ⋮ の4アイコン、検索欄は薄グレー',
      (tester) async {
    await _pumpHomePage(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFFF5F5F7));
    final tabBarBackground = tester.widget<ColoredBox>(
      find
          .ancestor(of: find.byType(TabBar), matching: find.byType(ColoredBox))
          .first,
    );
    expect(tabBarBackground.color, const Color(0xFFFFFFFF));
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, const Color(0xFFFFFFFF));

    final appBarFinder = find.byType(AppBar);
    expect(
      find.descendant(of: appBarFinder, matching: find.byIcon(Icons.menu)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: appBarFinder, matching: find.byIcon(Icons.add)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: appBarFinder,
        matching: find.byIcon(Icons.search),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: appBarFinder,
        matching: find.byIcon(Icons.more_vert),
      ),
      findsOneWidget,
    );
    final addIcon = tester.widget<Icon>(
      find.descendant(of: appBarFinder, matching: find.byIcon(Icons.add)),
    );
    expect(addIcon.color, const Color(0xFF1D1D1F));

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    final searchField = tester.widget<TextField>(find.byType(TextField));
    expect(searchField.decoration!.filled, isTrue);
    expect(searchField.decoration!.fillColor, const Color(0xFFF0F0F2));
  });

  testWidgets('検索結果の盤タイルはホームと同じ余白・列数・タイル部品を使う',
      (tester) async {
    await _pumpHomePage(tester);

    final homeGrid = tester.widget<GridView>(find.byType(GridView));
    expect(homeGrid.padding, KifTileStyle.gridPadding);
    final homeDelegate =
        homeGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(homeDelegate.crossAxisCount, 2);
    expect(homeDelegate.crossAxisSpacing, 10);
    expect(homeDelegate.mainAxisSpacing, 16);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'geo');
    await tester.pumpAndSettle();

    final searchGrid = tester.widget<GridView>(find.byType(GridView));
    expect(searchGrid.padding, KifTileStyle.gridPadding);
    final searchDelegate = searchGrid.gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(searchDelegate.crossAxisCount, homeDelegate.crossAxisCount);
    expect(searchDelegate.crossAxisSpacing, homeDelegate.crossAxisSpacing);
    expect(searchDelegate.mainAxisSpacing, homeDelegate.mainAxisSpacing);
    expect(searchDelegate.mainAxisExtent, homeDelegate.mainAxisExtent);
    expect(find.byType(KifGridItem), findsNWidgets(3));
    expect(find.text('タブA'), findsNothing);
    expect(find.text('タブB'), findsNothing);
  });

  testWidgets('グリッドの削除モードでは丸チェックと青枠で選択でき、下バッジで削除できる',
      (tester) async {
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, kifDao: kifDao);
    await _enterDeleteMode(tester);

    final unselectedCircle = tester.widget<Container>(
      find.byKey(const ValueKey('kif_select_11')),
    );
    expect(
      (unselectedCircle.decoration! as BoxDecoration).color,
      const Color(0xB3FFFFFF),
    );

    await tester.tap(find.byKey(const ValueKey('grid_11')));
    await tester.pumpAndSettle();

    final selectedCircle = tester.widget<Container>(
      find.byKey(const ValueKey('kif_select_11')),
    );
    expect(
      (selectedCircle.decoration! as BoxDecoration).color,
      const Color(0xFF0071E3),
    );
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('1件を削除する'), findsOneWidget);

    final selectedCard = tester.widget<Container>(
      find.byKey(const ValueKey('kif_card_11')),
    );
    final border = (selectedCard.foregroundDecoration! as BoxDecoration)
        .border! as Border;
    expect(border.top.color, const Color(0xFF0071E3));
    expect(border.top.width, 3.0);

    await tester.tap(find.byType(DeleteSelectionBadge));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, '削除'));
    await tester.pumpAndSettle();

    expect(kifDao.deletedIds, contains(11));
    expect(find.text('geo one'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('並び替えモードで掴んだ盤タイルは約1.05倍に拡大され影で浮く',
      variant: TargetPlatformVariant.only(TargetPlatform.android), (tester) async {
    await _pumpHomePage(tester);
    await _enterSortMode(tester);

    final gesture = await tester.startGesture(tester.getCenter(find.text('geo one')));
    await tester.pump();
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await tester.pump();

    final proxy = find.byKey(const ValueKey('sort_grid_drag_proxy'));
    expect(proxy, findsOneWidget);
    final material = tester.widget<Material>(proxy);
    expect(material.elevation, greaterThan(0));

    final transform = tester.widget<Transform>(
      find.ancestor(of: proxy, matching: find.byType(Transform)).first,
    );
    expect(transform.transform.storage[0], moreOrLessEquals(1.05, epsilon: 0.001));
    expect(transform.transform.storage[5], moreOrLessEquals(1.05, epsilon: 0.001));

    await gesture.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('横向き・タブレットでは列数を自動調整する', (tester) async {
    Future<void> pumpAt(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: KifListWidget(
            key: UniqueKey(),
            tabId: 1,
            mode: AppMode.normal,
            onRefresh: () {},
            kifDao: _FakeKifDao(_kifs()),
          ),
        ),
      ));
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/images/initial.png'),
          tester.element(find.byType(Scaffold)),
        );
      });
      await tester.pumpAndSettle();
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 横向きスマホ: 幅800 - 余白32 = 768、768 / 210 = 3.66 → 4列
    await pumpAt(const Size(800, 400));
    var delegate = tester.widget<GridView>(find.byType(GridView)).gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);

    // タブレット縦向き: 短辺800なので2列固定にせず自動調整する
    await pumpAt(const Size(800, 1200));
    delegate = tester.widget<GridView>(find.byType(GridView)).gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 4);
  });

  testWidgets('空タブの「棋譜を追加する」は白背景・非選択タブ文字色のボタン', (tester) async {
    final emptyKifDao = _FakeKifDao({1: [], 2: []});
    await _pumpHomePage(tester, kifDao: emptyKifDao);

    final buttonFinder = find.widgetWithText(OutlinedButton, '棋譜を追加する');
    expect(buttonFinder, findsOneWidget);
    final button = tester.widget<OutlinedButton>(buttonFinder);
    expect(
      button.style!.backgroundColor!.resolve(<WidgetState>{}),
      const Color(0xFFFFFFFF),
    );
    expect(
      button.style!.foregroundColor!.resolve(<WidgetState>{}),
      const Color(0xFF6E6E73),
    );
  });
}
