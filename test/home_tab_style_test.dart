import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

TabBar _tabBar(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar));

List<InkWell> _tabInkWells(WidgetTester tester) => tester
    .widgetList<InkWell>(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.byType(InkWell),
      ),
    )
    .toList();

TextStyle _tabTextStyle(WidgetTester tester, String title) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
  final span = paragraph.text as TextSpan;
  return span.style!;
}

void _expectSelectedPill(WidgetTester tester) {
  final tabBar = _tabBar(tester);

  // 青い下線インジケーターではなく、黒っぽい角丸バッジを使う。
  expect(tabBar.indicator, isNot(isA<UnderlineTabIndicator>()));
  expect(tabBar.indicator, isA<BoxDecoration>());
  final decoration = tabBar.indicator! as BoxDecoration;
  expect(decoration.color, const Color(0xFF333333));
  expect(decoration.borderRadius, BorderRadius.circular(18));

  // タブ下の区切り線も表示しない。
  expect(tabBar.dividerColor, Colors.transparent);
}

void _expectSelectedAndUnselected(
  WidgetTester tester, {
  required String selected,
  required String unselected,
}) {
  final selectedStyle = _tabTextStyle(tester, selected);
  expect(selectedStyle.color, Colors.white);
  expect(selectedStyle.fontWeight, FontWeight.bold);

  final unselectedStyle = _tabTextStyle(tester, unselected);
  expect(unselectedStyle.color, const Color(0xFF6E6E73));
  expect(unselectedStyle.fontWeight, FontWeight.normal);
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_tab_style_test');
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

  testWidgets('選択中タブはグレーピル＋黒太字で、下線がない', (tester) async {
    await _pumpHomePage(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFFF5F5F7));
    _expectSelectedPill(tester);
    _expectSelectedAndUnselected(
      tester,
      selected: 'タブA',
      unselected: 'タブB',
    );
  });

  testWidgets('タブ押下時の波紋・ハイライト（影）を表示しない', (tester) async {
    await _pumpHomePage(tester);

    expect(_tabBar(tester).splashFactory, NoSplash.splashFactory);

    void expectNoHighlight(Iterable<InkWell> inkWells) {
      expect(inkWells, isNotEmpty);
      for (final inkWell in inkWells) {
        expect(inkWell.splashFactory, NoSplash.splashFactory);
        for (final state in <WidgetState>{
          WidgetState.pressed,
          WidgetState.hovered,
          WidgetState.focused,
        }) {
          expect(
            inkWell.overlayColor?.resolve(<WidgetState>{state}),
            Colors.transparent,
          );
        }
      }
    }

    expectNoHighlight(_tabInkWells(tester));

    // 押下中も未選択タブに影・ハイライトが現れない。
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('タブB')),
    );
    await tester.pump();
    expectNoHighlight(_tabInkWells(tester));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('タブを切り替えるとピルの選択表示が移動する', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();

    _expectSelectedPill(tester);
    _expectSelectedAndUnselected(
      tester,
      selected: 'タブB',
      unselected: 'タブA',
    );
  });

  testWidgets('編集・削除・並び替えモードでもタブ表示は同じ', (tester) async {
    await _pumpHomePage(tester);

    // 編集モード
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    // 編集モードの選択ピルはタブ内で描くため、TabBar のインジケーターは使わない。
    final editIndicator = _tabBar(tester).indicator! as BoxDecoration;
    expect(editIndicator.color, Colors.transparent);
    final selectedEditPill = tester.widget<Container>(
      find.byKey(const ValueKey('tab_edit_pill_1')),
    );
    expect(
      (selectedEditPill.decoration! as BoxDecoration).color,
      const Color(0xFF333333),
    );
    _expectSelectedAndUnselected(
      tester,
      selected: 'タブA',
      unselected: 'タブB',
    );
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // 削除モード
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜を削除する'));
    await tester.pumpAndSettle();
    _expectSelectedPill(tester);
    _expectSelectedAndUnselected(
      tester,
      selected: 'タブA',
      unselected: 'タブB',
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // 並び替えモード
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    _expectSelectedPill(tester);
    _expectSelectedAndUnselected(
      tester,
      selected: 'タブA',
      unselected: 'タブB',
    );
  });
}
