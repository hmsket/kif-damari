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
import 'package:kifdamari/widgets/delete_selection_badge.dart';
import 'package:kifdamari/widgets/kif_list_widget.dart';

class _FakeTabDao extends TabDao {
  _FakeTabDao(this.tabs, this.kifsByTab);

  final List<TabEntity> tabs;
  final Map<int, List<KifEntity>> kifsByTab;
  final List<int> deletedTabIds = [];

  @override
  Future<List<TabEntity>> getAllTabs() async => List.of(tabs);

  @override
  Future<void> deleteTabs(List<int> ids) async {
    deletedTabIds.addAll(ids);
    tabs.removeWhere((tab) => ids.contains(tab.id));
    for (final id in ids) {
      kifsByTab.remove(id);
    }
  }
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
  await tester.tap(find.byIcon(Icons.delete));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を削除する'));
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

  testWidgets('ゴミ箱ボタンのプルダウンにタブ削除と棋譜削除の2項目が出る', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();

    expect(find.text('タブを削除する'), findsOneWidget);
    expect(find.text('棋譜を削除する'), findsOneWidget);
  });

  testWidgets('棋譜削除モードでタブ左チェックボックスが全選択・全解除・中間状態になる', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final tabCheckbox = find.byKey(const ValueKey('tab_select_1'));
    expect(tabCheckbox, findsOneWidget);
    expect(tester.widget<Checkbox>(tabCheckbox).value, isFalse);

    await tester.tap(tabCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(tabCheckbox).value, isTrue);
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(tabCheckbox).value, isNull);
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(tabCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(tabCheckbox).value, isTrue);
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(tabCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(tabCheckbox).value, isFalse);
    expect(find.textContaining('件を削除'), findsNothing);
  });

  testWidgets('件数バッジは一覧に重なり、バッジの左右に余分な領域がない', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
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
    await _pumpHomePage(tester, _FakeTabDao(_tabs(), kifsByTab), kifDao);

    await _enterDeleteMode(tester);
    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();

    expect(find.text('1件を削除する'), findsOneWidget);
    await tester.tap(find.byType(DeleteSelectionBadge));
    await tester.pumpAndSettle();

    expect(find.text('棋譜を削除します'), findsOneWidget);
    expect(find.text('選択した棋譜：1 件'), findsOneWidget);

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
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final appBar = find.byType(AppBar);
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.delete)),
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

  testWidgets('まだ開いていないタブのチェックボックスでも全選択できる', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await _enterDeleteMode(tester);

    final tabBCheckbox = find.byKey(const ValueKey('tab_select_2'));
    expect(tester.widget<Checkbox>(tabBCheckbox).value, isFalse);

    await tester.tap(tabBCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(tabBCheckbox).value, isTrue);
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();
    final kifCheckbox = tester.widget<Checkbox>(find.descendant(
      of: find.byKey(const ValueKey('list_21')),
      matching: find.byType(Checkbox),
    ));
    expect(kifCheckbox.value, isTrue);
  });

  testWidgets('タブ削除ダイアログの文言・枠線・行背景色・ボタン文言が仕様どおり', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タブを削除する'));
    await tester.pumpAndSettle();

    final dialog = find.byType(Dialog);

    expect(
      find.descendant(of: dialog, matching: find.text('タブを削除')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('タブを削除します')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('削除するタブを選択してください'),
      ),
      findsNothing,
    );

    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('delete_tab_row_1')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null,
        ),
      ),
      findsNothing,
    );

    final firstRow = tester.widget<Container>(
      find.byKey(const ValueKey('delete_tab_row_1')),
    );
    final secondRow = tester.widget<Container>(
      find.byKey(const ValueKey('delete_tab_row_2')),
    );
    expect(firstRow.color, const Color(0xFFFAFAFA));
    expect(secondRow.color, const Color(0xFFF0F0F0));

    expect(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(ElevatedButton, '確認'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(ElevatedButton, '進む'),
      ),
      findsNothing,
    );
  });

  testWidgets('タブ削除ダイアログの全選択チェックで全タブのチェックが切り替わる', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タブを削除する'));
    await tester.pumpAndSettle();

    final allCheckbox =
        find.byKey(const ValueKey('delete_all_tabs_checkbox'));
    final tab1Checkbox = find.byKey(const ValueKey('delete_tab_checkbox_1'));
    final tab2Checkbox = find.byKey(const ValueKey('delete_tab_checkbox_2'));

    expect(tester.widget<Checkbox>(allCheckbox).value, isFalse);
    expect(tester.widget<Checkbox>(tab1Checkbox).value, isFalse);
    expect(tester.widget<Checkbox>(tab2Checkbox).value, isFalse);

    await tester.tap(allCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(allCheckbox).value, isTrue);
    expect(tester.widget<Checkbox>(tab1Checkbox).value, isTrue);
    expect(tester.widget<Checkbox>(tab2Checkbox).value, isTrue);

    await tester.tap(allCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(allCheckbox).value, isFalse);
    expect(tester.widget<Checkbox>(tab1Checkbox).value, isFalse);
    expect(tester.widget<Checkbox>(tab2Checkbox).value, isFalse);
  });

  testWidgets('タブ削除ダイアログで一部選択時に全選択チェックが中間状態になる', (tester) async {
    await _pumpHomePage(
      tester,
      _FakeTabDao(_tabs(), _kifs()),
      _FakeKifDao(_kifs()),
    );

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タブを削除する'));
    await tester.pumpAndSettle();

    final allCheckbox =
        find.byKey(const ValueKey('delete_all_tabs_checkbox'));
    final tab1Checkbox = find.byKey(const ValueKey('delete_tab_checkbox_1'));
    final tab2Checkbox = find.byKey(const ValueKey('delete_tab_checkbox_2'));

    await tester.tap(tab1Checkbox);
    await tester.pumpAndSettle();

    expect(tester.widget<Checkbox>(allCheckbox).value, isNull);
    expect(tester.widget<Checkbox>(tab1Checkbox).value, isTrue);
    expect(tester.widget<Checkbox>(tab2Checkbox).value, isFalse);

    await tester.tap(allCheckbox);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(allCheckbox).value, isTrue);
    expect(tester.widget<Checkbox>(tab1Checkbox).value, isTrue);
    expect(tester.widget<Checkbox>(tab2Checkbox).value, isTrue);
  });

  testWidgets('タブ削除ダイアログで複数タブを確認経由で削除でき中の棋譜も消える', (tester) async {
    final kifsByTab = _kifs();
    final tabDao = _FakeTabDao(_tabs(), kifsByTab);
    final kifDao = _FakeKifDao(kifsByTab);
    await _pumpHomePage(tester, tabDao, kifDao);

    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タブを削除する'));
    await tester.pumpAndSettle();

    expect(find.text('削除するタブを選択してください'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('delete_tab_checkbox_1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('delete_tab_checkbox_2')));
    await tester.pump();

    await tester.tap(find.widgetWithText(ElevatedButton, '確認'));
    await tester.pumpAndSettle();

    expect(
      find.text('選択したタブと、中の棋譜がすべて削除されます'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(ElevatedButton, '削除'));
    await tester.pumpAndSettle();

    expect(tabDao.deletedTabIds, containsAll(<int>[1, 2]));
    expect(tabDao.tabs, isEmpty);
    expect(kifsByTab, isEmpty);
    expect(find.text('タブを追加する'), findsOneWidget);

    await _drainSnackbar(tester);
  });
}
