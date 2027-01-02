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
import 'package:kifdamari/widgets/kif_tile_style.dart';

class _FakeTabDao extends TabDao {
  @override
  Future<List<TabEntity>> getAllTabs() async => [
        TabEntity(id: 1, title: 'タブA', tabOrder: 0),
        TabEntity(id: 2, title: 'タブB', tabOrder: 1),
      ];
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

Finder _tabPencils() => find.descendant(
      of: find.byType(TabBar),
      matching: find.byIcon(Icons.edit_outlined),
    );

BoxDecoration _tabPillDecoration(WidgetTester tester, int tabId) {
  final pill = tester.widget<Container>(
    find.byKey(ValueKey('tab_edit_pill_$tabId')),
  );
  return pill.decoration! as BoxDecoration;
}

List<Icon> _tabPencilIcons(WidgetTester tester) => tester
    .widgetList<Icon>(_tabPencils())
    .toList();

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_tab_pencil_test');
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

  testWidgets('編集モードのタブは右側に区切り線と鉛筆アイコン付きの角丸ピルになる',
      (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    // 全タブ (選択中・未選択) に鉛筆アイコンが表示される。
    expect(_tabPencils(), findsNWidgets(2));

    // タイトルの右側に区切り線、さらに右に鉛筆アイコンが並ぶ。
    for (final entry in {'タブA': 1, 'タブB': 2}.entries) {
      final titleRect = tester.getRect(find.text(entry.key));
      final dividerRect = tester.getRect(
        find.byKey(ValueKey('tab_edit_divider_${entry.value}')),
      );
      final iconRect = tester.getRect(
        find.descendant(
          of: find.byKey(ValueKey('tab_edit_pill_${entry.value}')),
          matching: find.byIcon(Icons.edit_outlined),
        ),
      );
      expect(dividerRect.left, greaterThan(titleRect.right));
      expect(iconRect.left, greaterThan(dividerRect.right));
    }

    // 選択中タブは黒ピルに白い鉛筆、未選択タブは淡い緑ピルに緑の鉛筆。
    var icons = _tabPencilIcons(tester);
    expect(icons[0].color, Colors.white);
    expect(icons[1].color, Colors.green);

    var selectedPill = _tabPillDecoration(tester, 1);
    expect(selectedPill.color, KifTileStyle.selectedTabBackground);
    expect(selectedPill.borderRadius, BorderRadius.circular(18));
    var unselectedPill = _tabPillDecoration(tester, 2);
    expect(unselectedPill.color, Colors.green.shade50);
    expect(unselectedPill.borderRadius, BorderRadius.circular(18));

    // タブを切り替えると選択状態に合わせて色が入れ替わる。
    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();

    expect(_tabPencils(), findsNWidgets(2));
    icons = _tabPencilIcons(tester);
    expect(icons[0].color, Colors.green);
    expect(icons[1].color, Colors.white);
    selectedPill = _tabPillDecoration(tester, 2);
    expect(selectedPill.color, KifTileStyle.selectedTabBackground);
    unselectedPill = _tabPillDecoration(tester, 1);
    expect(unselectedPill.color, Colors.green.shade50);
  });

  testWidgets('タブ切り替え途中でもピルの背景色と文字色が一致する', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('タブB'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      _tabPillDecoration(tester, 2).color,
      KifTileStyle.selectedTabBackground,
    );
    expect(
      tester.widget<Text>(find.text('タブB')).style?.color,
      Colors.white,
    );
    expect(_tabPillDecoration(tester, 1).color, Colors.green.shade50);
    expect(
      tester.widget<Text>(find.text('タブA')).style?.color,
      KifTileStyle.secondaryText,
    );
    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect(
      (tabBar.indicator! as BoxDecoration).color,
      Colors.transparent,
    );

    await tester.pumpAndSettle();
  });

  testWidgets('鉛筆アイコンをタップするとタブ編集ダイアログが開く', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    await tester.tap(_tabPencils().first);
    await tester.pumpAndSettle();

    expect(find.text('タブ名を編集'), findsOneWidget);
    expect(find.text('更新'), findsOneWidget);
  });
}
