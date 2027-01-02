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
import 'package:kifdamari/widgets/delete_guide_badge.dart';
import 'package:kifdamari/widgets/delete_selection_badge.dart';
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
  Future<List<KifEntity>> getKifsByTab(int tabId) async {
    return List.of(kifsByTab[tabId] ?? const <KifEntity>[]);
  }

  @override
  Future<void> deleteKifs(List<int> ids) async {
    deletedIds.addAll(ids);
    for (final kifs in kifsByTab.values) {
      kifs.removeWhere((item) => ids.contains(item.id));
    }
  }
}

KifEntity _kif({
  required int id,
  required int tabId,
  required int order,
  required String title,
}) {
  return KifEntity(
    id: id,
    tabId: tabId,
    kifId: order + 1,
    title: title,
    detail: '',
    kifOrder: order,
    kifPath: '',
    color: 0xFFFFFFFF,
  );
}

List<TabEntity> _tabs() => [
      TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      TabEntity(id: 2, title: 'タブB', tabOrder: 1),
    ];

Map<int, List<KifEntity>> _kifs() => {
      1: [
        _kif(id: 11, tabId: 1, order: 0, title: '棋譜A'),
        _kif(id: 12, tabId: 1, order: 1, title: '棋譜B'),
      ],
      2: [
        _kif(id: 21, tabId: 2, order: 0, title: '棋譜C'),
      ],
    };

Future<void> _pumpHomePage(
  WidgetTester tester,
  _FakeTabDao tabDao,
  _FakeKifDao kifDao,
) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: HomePage(
      tabDao: tabDao,
      kifDao: kifDao,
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
}

Future<void> _drainSnackbar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_delete_flow_test');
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
  });

  testWidgets('⋮メニューの削除から直接削除モードに入り、子項目は表示されない', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();

    expect(find.text('削除モード'), findsOneWidget);
    expect(find.text('タブを削除する'), findsNothing);
    expect(find.text('棋譜を削除する'), findsNothing);
  });

  testWidgets('削除モードのタブはゴミ箱アイコン付きのピルで、チェックボックスは表示しない', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final tabIcons = find.descendant(
      of: find.byType(TabBar),
      matching: find.byIcon(Icons.delete_outline),
    );
    expect(tabIcons, findsNWidgets(2));
    var icons = tester.widgetList<Icon>(tabIcons).toList();
    expect(icons[0].color, Colors.white);
    expect(icons[1].color, Colors.red[700]);

    final pillPainter = tester
        .widget<CustomPaint>(
          find.byKey(const ValueKey('edit_tab_pill_background')),
        )
        .painter! as EditTabPillPainter;
    expect(pillPainter.color, KifTileStyle.background);
    expect(pillPainter.borderColor, KifTileStyle.cardBorder);
    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect(
      (tabBar.indicator! as BoxDecoration).color,
      KifTileStyle.selectedTabBackground,
    );
    expect(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.byType(Checkbox),
      ),
      findsNothing,
    );

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();

    final switchedIcons = find.descendant(
      of: find.byType(TabBar),
      matching: find.byIcon(Icons.delete_outline),
    );
    icons = tester.widgetList<Icon>(switchedIcons).toList();
    expect(icons[0].color, Colors.red[700]);
    expect(icons[1].color, Colors.white);
    expect(find.byKey(const ValueKey('tab_delete_pill_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab_delete_pill_2')), findsOneWidget);
  });

  testWidgets('削除モードのタブのゴミ箱アイコンをタップするとタブ削除ダイアログが開く', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final tabTrash = find.descendant(
      of: find.byKey(const ValueKey('tab_delete_pill_1')),
      matching: find.byIcon(Icons.delete_outline),
    );
    await tester.tap(tabTrash);
    await tester.pumpAndSettle();

    expect(find.text('タブを削除します'), findsOneWidget);
    expect(find.text('選択したタブ：タブA'), findsOneWidget);
    expect(find.text('タブ内の棋譜もすべて削除されます'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'キャンセル'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'キャンセル'), findsNothing);

    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
  });

  testWidgets('選択が0件のときは削除ガイドバッジが表示され、選択すると件数バッジに切り替わる',
      (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    expect(find.byType(DeleteGuideBadge), findsOneWidget);
    expect(find.text(DeleteGuideBadge.message), findsOneWidget);
    expect(find.byType(DeleteSelectionBadge), findsNothing);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteGuideBadge), findsNothing);
    expect(find.byType(DeleteSelectionBadge), findsOneWidget);
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteGuideBadge), findsOneWidget);
    expect(find.byType(DeleteSelectionBadge), findsNothing);
  });

  testWidgets('棋譜削除モードで「すべて選択」チェックボックスが全選択・全解除・中間状態になる', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    expect(find.text('すべて選択 (2件)'), findsOneWidget);
    final selectAll =
        find.byKey(const ValueKey('delete_select_all_checkbox_1'));
    expect(selectAll, findsOneWidget);
    expect(tester.widget<Checkbox>(selectAll).value, isFalse);

    // 文言をタップしても全選択・全解除できる。
    await tester.tap(find.text('すべて選択 (2件)'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isTrue);
    expect(find.text('2件を削除する'), findsOneWidget);
    await tester.tap(find.text('すべて選択 (2件)'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isFalse);
    expect(find.textContaining('件を削除'), findsNothing);

    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isTrue);
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isNull);
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isTrue);
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isFalse);
    expect(find.textContaining('件を削除'), findsNothing);
  });

  testWidgets('件数バッジは一覧に重なり、バッジの左右に余分な領域がない', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);
    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteSelectionBadge), findsOneWidget);

    final badgeRect = tester.getRect(find.byType(DeleteSelectionBadge));
    final listRect = tester.getRect(find.byType(KifListWidget).first);

    // 一覧の描画領域がバッジの後ろまで続き、バッジの左右には
    // 一覧の内容が見えていることを確認する。
    expect(badgeRect.top, lessThan(listRect.bottom));
    expect(listRect.left, lessThan(badgeRect.left));
    expect(listRect.right, greaterThan(badgeRect.right));

    // バッジを包む領域もバッジ本体と同じ横幅で、左右に余分な領域がない。
    final overlaySize = tester.getSize(
      find.byKey(const ValueKey('delete_selection_badge_overlay')),
    );
    expect(overlaySize.width, DeleteSelectionBadge.badgeWidth);
  });

  testWidgets('選択中に下部バッジをタップすると削除確認ダイアログが開き削除できる', (tester) async {
    final kifsByTab = _kifs();
    final kifDao = _FakeKifDao(kifsByTab);
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterDeleteMode(tester);
    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();

    expect(find.text('1件を削除する'), findsOneWidget);
    await tester.tap(find.byType(DeleteSelectionBadge));
    await tester.pumpAndSettle();

    expect(find.text('棋譜を削除します'), findsOneWidget);
    expect(find.text('選択した棋譜：1 件'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'キャンセル'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'キャンセル'), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, '削除'));
    await tester.pumpAndSettle();

    expect(kifDao.deletedIds, contains(11));
    expect(find.text('棋譜A'), findsNothing);
    expect(find.textContaining('件を削除'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('削除モードのヘッダーにゴミ箱ボタンがなく、×が右端にある', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final appBar = find.byType(AppBar);
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.delete_outlined)),
      findsNothing,
    );
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.check)),
      findsNothing,
    );

    final closeButton = find.ancestor(
      of: find.descendant(of: appBar, matching: find.byIcon(Icons.close)),
      matching: find.byType(IconButton),
    );
    expect(closeButton, findsOneWidget);

    final appBarRect = tester.getRect(appBar);
    final closeRect = tester.getRect(closeButton);
    expect(closeRect.right, closeTo(appBarRect.right, 24.0));
  });

  testWidgets('「すべて選択」は表示中のタブの棋譜だけを選択する', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();

    expect(find.text('すべて選択 (1件)'), findsOneWidget);
    final selectAll =
        find.byKey(const ValueKey('delete_select_all_checkbox_2'));
    expect(tester.widget<Checkbox>(selectAll).value, isFalse);

    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(selectAll).value, isTrue);
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブA'));
    await tester.pumpAndSettle();
    final selectAllA = tester.widget<Checkbox>(
      find.byKey(const ValueKey('delete_select_all_checkbox_1')),
    );
    expect(selectAllA.value, isFalse);
  });
}
