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
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_delete_tabs_test');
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

  testWidgets('タブをまたいで選択した棋譜をまとめて削除できる', (tester) async {
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterDeleteMode(tester);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜C'));
    await tester.pumpAndSettle();
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブA'));
    await tester.pumpAndSettle();
    expect(find.text('2件を削除する'), findsOneWidget);

    await tester.tap(find.byType(DeleteSelectionBadge));
    await tester.pumpAndSettle();
    expect(find.text('選択した棋譜：2 件'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, '削除'));
    await tester.pumpAndSettle();

    expect(kifDao.deletedIds, containsAll(<int>[11, 21]));
    expect(
      kifDao.kifsByTab[1]!.map((kif) => kif.title).toList(),
      ['棋譜B'],
    );
    expect(kifDao.kifsByTab[2], isEmpty);
    expect(find.textContaining('件を削除'), findsNothing);

    // 削除したタブへ移動しても、削除済みの棋譜が残って見えないこと。
    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();
    expect(find.text('棋譜C'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('タブを往復しても選択状態と件数が保持される', (tester) async {
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterDeleteMode(tester);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.text('タブA'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    final checkbox = tester.widget<Checkbox>(find.descendant(
      of: find.byKey(const ValueKey('list_11')),
      matching: find.byType(Checkbox),
    ));
    expect(checkbox.value, isTrue);
  });

  testWidgets('削除モードを終了すると選択がクリアされる', (tester) async {
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterDeleteMode(tester);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('件を削除'), findsNothing);

    await _enterDeleteMode(tester);
    final checkbox = tester.widget<Checkbox>(find.descendant(
      of: find.byKey(const ValueKey('list_11')),
      matching: find.byType(Checkbox),
    ));
    expect(checkbox.value, isFalse);
    expect(find.textContaining('件を削除'), findsNothing);
  });
}
