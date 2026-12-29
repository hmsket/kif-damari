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
import 'package:kifdamari/widgets/circular_icon_background.dart';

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

Finder _tabPencilBadges() => find.descendant(
      of: find.byType(TabBar),
      matching: find.byType(CircularIconBackground),
    );

Finder _tabPencils() => find.descendant(
      of: find.byType(TabBar),
      matching: find.byIcon(Icons.edit_outlined),
    );

void _expectWhiteCircleWithShadow(WidgetTester tester, Finder badges) {
  final containers = tester
      .widgetList<Container>(
        find.descendant(of: badges, matching: find.byType(Container)),
      )
      .toList();
  expect(containers, isNotEmpty);

  for (final container in containers) {
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, Colors.white);
    expect(decoration.shape, BoxShape.circle);

    final shadows = decoration.boxShadow;
    expect(shadows, isNotNull);
    expect(shadows, isNotEmpty);
    expect(shadows!.first.color, const Color(0x26000000));
    expect(shadows.first.blurRadius, 4);
    expect(shadows.first.offset, const Offset(0, 1));
  }
}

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

  testWidgets('編集モードの全タブの鉛筆アイコンに白丸＋薄い影がつく', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    // 全タブ (選択中・未選択) に鉛筆バッジが表示される。
    expect(_tabPencils(), findsNWidgets(2));
    expect(_tabPencilBadges(), findsNWidgets(2));
    _expectWhiteCircleWithShadow(tester, _tabPencilBadges());

    // タブを切り替えても両方のタブにバッジが残る。
    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();

    expect(_tabPencils(), findsNWidgets(2));
    expect(_tabPencilBadges(), findsNWidgets(2));
    _expectWhiteCircleWithShadow(tester, _tabPencilBadges());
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
