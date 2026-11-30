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
import 'package:kifdamari/widgets/kif_item_widget.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';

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
}

KifEntity _kif({required int id, required int order, required String title}) {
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

List<KifEntity> _kifs() => [
      _kif(id: 11, order: 0, title: '棋譜A'),
      _kif(id: 12, order: 1, title: '棋譜B'),
      _kif(id: 13, order: 2, title: '棋譜C'),
      _kif(id: 14, order: 3, title: '棋譜D'),
    ];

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

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_grid_layout_test');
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
    await AppSettings().set('thumbnailSize', 120);
  });

  testWidgets('グリッドは2列で画面幅を割り切って埋め、サムネイルが列幅近くまで大きい',
      (tester) async {
    await _pumpHomePage(tester);

    final cards = find.byType(KifGridItem);
    expect(cards, findsNWidgets(4));

    final first = tester.getRect(cards.at(0));
    final second = tester.getRect(cards.at(1));
    final third = tester.getRect(cards.at(2));

    // 縦画面は2分割。1行目に2枚、3枚目は次の行に並ぶ。
    expect(second.top, closeTo(first.top, 0.5));
    expect(third.top, greaterThan(first.bottom));
    expect(first.width, closeTo(second.width, 0.5));

    // 画面端の余白とカード間隔を詰めて、画面幅を割り切って埋める。
    expect(first.left, lessThanOrEqualTo(4));
    expect(second.right, greaterThanOrEqualTo(396));
    expect(second.left - first.right, lessThanOrEqualTo(4));

    // サムネイル領域は列幅いっぱい近くまで広がる（旧表示のセル幅より大きい）。
    final thumb = tester.getSize(
      find.byKey(const ValueKey('grid_thumbnail_11')),
    );
    expect(thumb.width, closeTo(first.width, 0.5));
    expect(thumb.width, greaterThan(190));
  });

  testWidgets('グリッドのサムネイルは設定「サムネイルの大きさ」に左右されない',
      (tester) async {
    await _pumpHomePage(tester);

    final thumbFinder = find.byKey(const ValueKey('grid_thumbnail_11'));
    final before = tester.getSize(thumbFinder);

    await tester.runAsync(() => AppSettings().set('thumbnailSize', 180));
    await tester.pumpAndSettle();

    final after = tester.getSize(thumbFinder);
    expect(after, before);
  });

  testWidgets('リスト表示のサムネイルは設定「サムネイルの大きさ」に従う',
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    await tester.runAsync(() => AppSettings().set('thumbnailSize', 120));
    await _pumpHomePage(tester);

    final listItem = find.byKey(const ValueKey('list_11'));
    Size thumbSize() => tester.getSize(
          find
              .descendant(
                of: find.descendant(
                  of: listItem,
                  matching: find.byType(KifItemWidget),
                ),
                matching: find.byType(SizedBox),
              )
              .first,
        );

    expect(thumbSize().width, 120);

    await tester.runAsync(() => AppSettings().set('thumbnailSize', 180));
    await tester.pumpAndSettle();

    expect(thumbSize().width, 180);
  });
}
