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
import 'package:kifdamari/widgets/kif_list_item.dart';

class _FakeTabDao extends TabDao {
  @override
  Future<List<TabEntity>> getAllTabs() async => [
        TabEntity(id: 1, title: 'タブA', tabOrder: 0),
        TabEntity(id: 2, title: 'タブB', tabOrder: 1),
      ];
}

class _FakeKifDao extends KifDao {
  _FakeKifDao(this.kifs);

  final List<KifEntity> kifs;

  @override
  Future<List<KifEntity>> getAllKifs() async => List.of(kifs);

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async =>
      kifs.where((kif) => kif.tabId == tabId).toList();
}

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
    detail: detail,
    kifOrder: order,
    kifPath: '',
    color: 0xFFFFFFFF,
  );
}

List<KifEntity> _kifs() => [
      _kif(
        id: 11,
        tabId: 1,
        order: 0,
        title: 'yryo1257 vs geo22',
        detail: '棋戦：テスト対局',
      ),
      _kif(
        id: 21,
        tabId: 2,
        order: 0,
        title: '別タブの棋譜',
        detail: '対局者：Geo選手',
      ),
      _kif(
        id: 31,
        tabId: 2,
        order: 1,
        title: 'ｙｒｙｏ１２５７ vs ｇｅｏ２２',
        detail: '',
      ),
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

Future<void> _search(WidgetTester tester, String query) async {
  await tester.tap(find.byIcon(Icons.search));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), query);
  await tester.pump();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_search_test');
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

  testWidgets('タイトルの部分一致が大文字小文字を問わずヒットする', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, 'geo');

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
  });

  testWidgets('大文字のクエリでもタイトルがヒットする', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, 'GEO');

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
  });

  testWidgets('全角文字のクエリでもタイトルがヒットする', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, 'ＧＥＯ');

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
  });

  testWidgets('全角のタイトルも半角クエリでヒットする', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, 'yryo1257');

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_31')), findsOneWidget);
  });

  testWidgets('詳細の部分一致が全タブ横断でヒットする', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, '対局者：geo');

    expect(find.byKey(const ValueKey('search_11')), findsNothing);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_tab_header_1')), findsNothing);
    expect(find.byKey(const ValueKey('search_tab_header_2')), findsOneWidget);
  });

  testWidgets('グリッド設定では検索結果もグリッド表示になる', (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    await _pumpHomePage(tester);

    await _search(tester, 'geo');

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(KifGridItem), findsNWidgets(3));
    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_31')), findsOneWidget);
    expect(find.text('タブA'), findsOneWidget);
    expect(find.text('タブB'), findsOneWidget);
    expect(find.byKey(const ValueKey('search_tab_header_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_tab_header_2')), findsOneWidget);
  });

  testWidgets('詳細設定ではホームと同じ詳細カードで表示しタブ名を出さない', (tester) async {
    await _pumpHomePage(tester);

    await _search(tester, 'geo');

    expect(find.byType(KifListItem), findsNWidgets(3));
    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_21')), findsOneWidget);
    expect(find.byKey(const ValueKey('search_31')), findsOneWidget);
    expect(find.text('タブA'), findsOneWidget);
    expect(find.text('タブB'), findsOneWidget);
  });

  testWidgets('検索結果はタブごとにタブ名と区切り線でグループ化される', (tester) async {
    await _pumpHomePage(tester);
    await _search(tester, 'geo');

    final headerA = find.byKey(const ValueKey('search_tab_header_1'));
    final headerB = find.byKey(const ValueKey('search_tab_header_2'));
    expect(headerA, findsOneWidget);
    expect(headerB, findsOneWidget);

    final tabAText = find.descendant(of: headerA, matching: find.text('タブA'));
    final tabBText = find.descendant(of: headerB, matching: find.text('タブB'));
    final lineA = find.descendant(of: headerA, matching: find.byType(Divider));
    final lineB = find.descendant(of: headerB, matching: find.byType(Divider));
    expect(tabAText, findsOneWidget);
    expect(tabBText, findsOneWidget);
    expect(lineA, findsOneWidget);
    expect(lineB, findsOneWidget);

    // タブ名の右側に区切り線が続く。
    expect(
      tester.getRect(lineA).left,
      greaterThan(tester.getRect(tabAText).right),
    );
    expect(
      tester.getRect(lineB).left,
      greaterThan(tester.getRect(tabBText).right),
    );

    // タブA → タブB の順に、各タブの棋譜がまとまって表示される。
    final item11 = tester.getRect(find.byKey(const ValueKey('search_11')));
    final item21 = tester.getRect(find.byKey(const ValueKey('search_21')));
    final item31 = tester.getRect(find.byKey(const ValueKey('search_31')));
    final headerARect = tester.getRect(headerA);
    final headerBRect = tester.getRect(headerB);
    expect(headerARect.top, lessThan(item11.top));
    expect(item11.bottom, lessThanOrEqualTo(headerBRect.top));
    expect(headerBRect.top, lessThan(item21.top));
    expect(item21.bottom, lessThanOrEqualTo(item31.top));
  });

  testWidgets('検索フィールドの左に戻るボタンがあり、×は入力時のみ表示され文字をクリアする', (tester) async {
    await _pumpHomePage(tester);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    final backRect = tester.getRect(find.byIcon(Icons.arrow_back));
    final fieldRect = tester.getRect(find.byType(TextField));
    expect(backRect.right, lessThanOrEqualTo(fieldRect.left));
    // titleSpacing: 0 相当で戻るボタンと検索フィールドの間隔を詰める。
    expect(fieldRect.left - backRect.right, lessThanOrEqualTo(16.0));
    // 未入力のときは×ボタンを表示しない。
    expect(find.byIcon(Icons.close), findsNothing);

    await tester.enterText(find.byType(TextField), 'geo');
    await tester.pumpAndSettle();

    // クリアボタン（×）は入力があるときだけ、検索フィールドの中に表示する。
    final clearIconFinder = find.byIcon(Icons.close);
    expect(clearIconFinder, findsOneWidget);
    final clearRect = tester.getRect(clearIconFinder);
    expect(clearRect.left, greaterThanOrEqualTo(fieldRect.left));
    expect(clearRect.right, lessThanOrEqualTo(fieldRect.right));
    expect(clearRect.top, greaterThanOrEqualTo(fieldRect.top));
    expect(clearRect.bottom, lessThanOrEqualTo(fieldRect.bottom));

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    await tester.tap(find.byTooltip('検索文字をクリア'));
    await tester.pumpAndSettle();

    // ×は検索画面を閉じず、入力文字だけをクリアする。
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byKey(const ValueKey('search_11')), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(find.byIcon(Icons.close), findsNothing);

    // 戻るボタンで検索を閉じる。
    await tester.tap(find.byTooltip('検索を閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TabBar), findsOneWidget);
  });

  testWidgets('検索中はタブバーを隠し閉じると元に戻る', (tester) async {
    await _pumpHomePage(tester);
    expect(find.byType(TabBar), findsOneWidget);

    await _search(tester, 'geo');
    expect(find.byType(TabBar), findsNothing);

    await tester.tap(find.byTooltip('検索を閉じる'));
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byKey(const ValueKey('search_11')), findsNothing);
  });

  testWidgets('検索展開中も即座にフォーカスされ入力できる', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    // 展開開始直後でも入力欄のタップを受け付ける。
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(editable.focusNode.hasFocus, isTrue);

    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.byType(TextField), 'geo');
    await tester.pump();

    expect(find.byKey(const ValueKey('search_11')), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('検索を閉じると逆再生してから元の表示へ戻る', (tester) async {
    await _pumpHomePage(tester);
    await _search(tester, 'geo');

    await tester.tap(find.byTooltip('検索を閉じる'));
    await tester.pump();

    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TabBar), findsNothing);

    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
