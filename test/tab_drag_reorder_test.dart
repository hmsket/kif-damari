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

class _FakeTabDao extends TabDao {
  _FakeTabDao(this.tabs);

  List<TabEntity> tabs;
  List<TabEntity>? savedOrder;

  @override
  Future<List<TabEntity>> getAllTabs() async => List.of(tabs);

  @override
  Future<void> updateAllTabOrders(List<TabEntity> tabs) async {
    savedOrder = List.of(tabs);
    this.tabs = List.of(tabs);
  }
}

class _FakeKifDao extends KifDao {
  @override
  Future<List<KifEntity>> getAllKifs() async => const [];

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => const [];
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_tab_drag_test');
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
    await AppSettings().set('homeHeaderShowEdit', false);
    await AppSettings().set('homeHeaderShowSort', false);
    await AppSettings().set('homeHeaderShowDelete', false);
  });

  testWidgets('並び替えモードでタブを長押しドラッグするとタブの順番が入れ替わる',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tabDao = _FakeTabDao([
      TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      TabEntity(id: 2, title: 'タブB', tabOrder: 1),
      TabEntity(id: 3, title: 'タブC', tabOrder: 2),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: HomePage(
        tabDao: tabDao,
        kifDao: _FakeKifDao(),
        useGoogleFonts: false,
      ),
    ));
    await tester.pumpAndSettle();

    // ⋮ の「並び替え」から並び替えモードへ入る。
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    expect(find.text('並び替えモード'), findsOneWidget);
    expect(find.text('タブ・棋譜を長押しして移動'), findsOneWidget);

    // タブAを長押ししてタブCの位置までドラッグする。
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('タブA')),
    );
    await tester.pump();
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));

    // 長押し中はつかんだタブがポインタに追随して表示される。
    final proxyFinder = find.byKey(const ValueKey('tab_drag_proxy'));
    expect(proxyFinder, findsOneWidget);
    final proxyBefore = tester.getRect(proxyFinder);

    final target = tester.getCenter(find.text('タブC'));
    await gesture.moveTo(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    final proxyAfter = tester.getRect(proxyFinder);
    expect(proxyAfter.left, greaterThan(proxyBefore.left));
    expect(proxyAfter.center.dx, closeTo(target.dx, 2.0));
    // 追随は横方向のみで、縦位置はタブバー内の元の位置に固定。
    expect(proxyAfter.top, closeTo(proxyBefore.top, 0.01));

    // 手を離す前から並び順がリアルタイムに入れ替わっている。
    var bx = tester.getCenter(find.text('タブB')).dx;
    var cx = tester.getCenter(find.text('タブC')).dx;
    var ax = tester.getCenter(find.text('タブA')).dx;
    expect(bx, lessThan(cx));
    expect(cx, lessThan(ax));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(proxyFinder, findsNothing);

    expect(
      tabDao.savedOrder?.map((tab) => tab.title).toList(),
      ['タブB', 'タブC', 'タブA'],
    );
    expect(find.text('タブA'), findsOneWidget);

    // 画面表示もドラッグ後の並び順になっている。
    ax = tester.getCenter(find.text('タブA')).dx;
    bx = tester.getCenter(find.text('タブB')).dx;
    cx = tester.getCenter(find.text('タブC')).dx;
    expect(bx, lessThan(cx));
    expect(cx, lessThan(ax));
  });
}
