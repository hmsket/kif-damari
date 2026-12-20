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
import 'package:kifdamari/widgets/kif_list_item.dart';

class _FakeTabDao extends TabDao {
  _FakeTabDao(this.tabs);

  final List<TabEntity> tabs;

  @override
  Future<List<TabEntity>> getAllTabs() async => List.of(tabs);
}

class _FakeKifDao extends KifDao {
  _FakeKifDao(this.kifsByTab);

  final Map<int, List<KifEntity>> kifsByTab;
  int getKifsByTabCallCount = 0;
  List<KifEntity>? lastSavedOrder;

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async {
    getKifsByTabCallCount++;
    return List.of(kifsByTab[tabId] ?? const <KifEntity>[]);
  }

  @override
  Future<void> updateAllKifOrders(List<KifEntity> kifs) async {
    lastSavedOrder = List.of(kifs);
    if (kifs.isEmpty) return;
    kifsByTab[kifs.first.tabId] = List.of(kifs);
  }

  @override
  Future<void> moveKifToTab(
    KifEntity kif,
    int targetTabId, {
    int? targetIndex,
  }) async {
    KifEntity? moved;
    final from = kifsByTab[kif.tabId];
    if (from != null) {
      final index = from.indexWhere((item) => item.id == kif.id);
      if (index >= 0) moved = from.removeAt(index);
    }
    final target = kifsByTab.putIfAbsent(targetTabId, () => <KifEntity>[]);
    final insertAt =
        (targetIndex ?? target.length).clamp(0, target.length).toInt();
    final source = moved ?? kif;
    target.insert(
      insertAt,
      KifEntity(
        id: source.id,
        tabId: targetTabId,
        kifId: insertAt + 1,
        title: source.title,
        detail: source.detail,
        kifOrder: insertAt,
        kifPath: source.kifPath,
        imgPath: source.imgPath,
        color: source.color,
      ),
    );
  }

  @override
  Future<void> deleteKifs(List<int> ids) async {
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

List<TabEntity> _tabs({int count = 2}) => [
      for (var i = 0; i < count; i++)
        TabEntity(id: i + 1, title: 'タブ${String.fromCharCode(65 + i)}', tabOrder: i),
    ];

Map<int, List<KifEntity>> _kifs() => {
      1: [
        _kif(id: 11, tabId: 1, order: 0, title: '棋譜A'),
        _kif(id: 12, tabId: 1, order: 1, title: '棋譜B'),
        _kif(id: 13, tabId: 1, order: 2, title: '棋譜C'),
      ],
      2: <KifEntity>[],
    };

/// 移動先のタブにもカードがある状態。切り替え先で「カードとカードの間」へ
/// 挿入できることを検証するために使う。
Map<int, List<KifEntity>> _kifsWithTargets() => {
      1: [
        _kif(id: 11, tabId: 1, order: 0, title: '移動元1'),
        _kif(id: 12, tabId: 1, order: 1, title: '移動元2'),
      ],
      2: [
        _kif(id: 21, tabId: 2, order: 0, title: '移動先1'),
        _kif(id: 22, tabId: 2, order: 1, title: '移動先2'),
        _kif(id: 23, tabId: 2, order: 2, title: '移動先3'),
        _kif(id: 24, tabId: 2, order: 3, title: '移動先4'),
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

Future<void> _enterSortMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('並び替え'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を並び替え'));
  await tester.pumpAndSettle();
}

/// カードを掴まずに、リスト上を左右へスワイプする。
Future<void> _swipeHorizontally(
  WidgetTester tester,
  Finder source, {
  required bool left,
}) async {
  final start = tester.getCenter(source);
  final delta = Offset(left ? -300 : 300, 0);
  final gesture = await tester.startGesture(start);
  await tester.pump();
  const steps = 10;
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(start + delta * (i / steps));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

double _textDx(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dx;

Future<TestGesture> _startLongPressDrag(WidgetTester tester, Finder card) async {
  final gesture = await tester.startGesture(tester.getCenter(card));
  await tester.pump();
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
  return gesture;
}

double get _screenWidth => 400;

Offset _edgePosition(WidgetTester tester, Finder card, {required bool right}) {
  final y = tester.getCenter(card).dy;
  final x = right ? _screenWidth - 5 : 5.0;
  return Offset(x, y);
}

/// 端ゾーンへ移動し、タブ切り替えが起こるまで待つ。
Future<void> _hoverAtEdge(
  WidgetTester tester,
  TestGesture gesture,
  Offset edge, {
  int switches = 1,
}) async {
  await gesture.moveTo(edge);
  // 最初の切り替え（約0.5秒）と、2回目以降（約0.7秒間隔）を待つ。
  await tester.pump(const Duration(milliseconds: 600));
  for (var i = 1; i < switches; i++) {
    await tester.pump(const Duration(milliseconds: 800));
  }
  // タブ切り替えアニメーションを完了させる。
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _reorderWithinTab(WidgetTester tester) async {
  final start = tester.getCenter(find.text('棋譜A'));
  final target = tester.getCenter(find.text('棋譜C'));
  final gesture = await _startLongPressDrag(tester, find.text('棋譜A'));
  // 実際のドラッグに近づけるため、少しずつ移動して並び替えを確定させる。
  for (var i = 1; i <= 10; i++) {
    await gesture.moveTo(Offset.lerp(start, target, i / 10)!);
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.up();
  await tester.pumpAndSettle();

  await tester.tap(find.byIcon(Icons.check));
  await tester.pumpAndSettle();
}

/// 操作完了時に表示される成功スナックバーのタイマーを消化する。
Future<void> _drainSnackbar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

/// 端ゾーンでタブを切り替えた後、遷移先のカード間にホバーすると
/// 挿入位置に隙間が空き、その位置へドロップできることを検証する。
Future<void> _dragIntoGapOnTargetTab(
  WidgetTester tester,
  _FakeKifDao kifDao, {
  required bool isGrid,
}) async {
  await tester.runAsync(
    () => AppSettings().set('homeViewMode', isGrid ? 'grid' : 'list'),
  );
  await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
  await _enterSortMode(tester);

  final source = find.text('移動元1');
  final gesture = await _startLongPressDrag(tester, source);
  await _hoverAtEdge(
    tester,
    gesture,
    _edgePosition(tester, source, right: true),
  );

  // タブBが表示され、まだ挿入用の隙間は出ていない。
  expect(find.text('移動先1'), findsOneWidget);
  final itemKeyPrefix = isGrid ? 'sort_grid_' : 'sort_';
  final firstKey = ValueKey('${itemKeyPrefix}21');
  final secondKey = ValueKey('${itemKeyPrefix}22');
  final firstBeforeRect = tester.getRect(find.byKey(firstKey));
  final secondBeforeRect = tester.getRect(find.byKey(secondKey));

  final insertion = isGrid
      ? Offset(
          (firstBeforeRect.center.dx + secondBeforeRect.center.dx) / 2,
          firstBeforeRect.center.dy,
        )
      : Offset(
          _screenWidth / 2,
          (firstBeforeRect.center.dy + secondBeforeRect.center.dy) / 2,
        );
  await gesture.moveTo(insertion);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 300));

  // 挿入位置より後ろのカードがずれて隙間が空く。
  final secondAfterRect = tester.getRect(find.byKey(secondKey));
  expect(secondAfterRect.top, greaterThan(secondBeforeRect.top + 10));
  if (isGrid) {
    expect(secondAfterRect.left, lessThan(secondBeforeRect.left));
  }

  await gesture.up();
  // ドロップ直後も、挿入位置より後ろのカードは隙間を空けた位置のまま
  // 動かないこと。実データ反映と隙間の解消がずれると、カードが一瞬
  // 本来の位置から散らばって見える。
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 30));
    final rect = tester.getRect(find.byKey(secondKey));
    expect(rect.left, closeTo(secondAfterRect.left, 0.5));
    expect(rect.top, closeTo(secondAfterRect.top, 0.5));
    expect(rect.width, closeTo(secondAfterRect.width, 0.5));
    expect(rect.height, closeTo(secondAfterRect.height, 0.5));
  }
  await tester.pumpAndSettle();

  expect(
    kifDao.kifsByTab[1]!.map((kif) => kif.title).toList(),
    ['移動元2'],
  );
  expect(
    kifDao.kifsByTab[2]!.map((kif) => kif.title).toList(),
    ['移動先1', '移動元1', '移動先2', '移動先3', '移動先4'],
  );
  // タブ切り替え・移動確定時にスナックバーは表示しない。
  expect(find.text('『タブB』へ移動しました'), findsNothing);

  await _drainSnackbar(tester);
}

/// 端ゾーンで切り替えた先の既存カードと同じ位置（カード中心）へ重ねて
/// ドロップしたとき、既存カードが優先される（既存カードの後ろへ挿入される）
/// ことを検証する。同一タブ内の Reorderable 標準挙動に合わせる。
Future<void> _dragOntoExistingCard(
  WidgetTester tester,
  _FakeKifDao kifDao, {
  required bool isGrid,
}) async {
  await tester.runAsync(
    () => AppSettings().set('homeViewMode', isGrid ? 'grid' : 'list'),
  );
  await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
  await _enterSortMode(tester);

  final itemKeyPrefix = isGrid ? 'sort_grid_' : 'sort_';
  final existingKey = ValueKey('${itemKeyPrefix}22');
  final nextKey = ValueKey('${itemKeyPrefix}23');
  final source = find.byKey(ValueKey('${itemKeyPrefix}11'));

  final gesture = await _startLongPressDrag(tester, source);
  await _hoverAtEdge(
    tester,
    gesture,
    _edgePosition(tester, source, right: true),
  );

  // 切り替え直後は端ゾーンに留まっているため挿入用の隙間は出ていない。
  expect(find.text('移動先2'), findsOneWidget);
  final existingBefore = tester.getRect(find.byKey(existingKey));
  final nextBefore = tester.getRect(find.byKey(nextKey));

  // 掴んだカードの中心を、既存カード（移動先2）の中心へ重ねる。
  await gesture.moveTo(existingBefore.center);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 300));

  // 既存カードは動かず、次のカードがずれて隙間が空く＝既存カード優先。
  final existingAfter = tester.getRect(find.byKey(existingKey));
  final nextAfter = tester.getRect(find.byKey(nextKey));
  if (isGrid) {
    expect(existingAfter.top, closeTo(existingBefore.top, 0.5));
    expect(existingAfter.left, closeTo(existingBefore.left, 0.5));
    expect(nextAfter.left, greaterThan(nextBefore.left + 10));
  } else {
    expect(existingAfter.top, closeTo(existingBefore.top, 0.5));
    expect(nextAfter.top, greaterThan(nextBefore.top + 10));
  }

  await gesture.up();
  await tester.pumpAndSettle();

  expect(
    kifDao.kifsByTab[2]!.map((kif) => kif.title).toList(),
    ['移動先1', '移動先2', '移動元1', '移動先3', '移動先4'],
  );
  await _drainSnackbar(tester);
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_sort_drag_test');
    Hive.init(hiveDir.path);
    await Hive.openBox('settings_box');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  testWidgets('グリッド: 並び替えモードでカードを持たずに横スワイプすると前後のタブへ移動する',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);
    expect(find.text('並び替えモード'), findsOneWidget);

    // 左スワイプで次のタブへ移動する。
    await _swipeHorizontally(tester, find.text('移動元1'), left: true);
    expect(find.text('並び替えモード'), findsOneWidget);
    expect(_textDx(tester, '移動先1'), greaterThanOrEqualTo(0));
    expect(_textDx(tester, '移動先1'), lessThan(_screenWidth));
    expect(_textDx(tester, '移動元1'), lessThan(0));

    // 右スワイプで前のタブへ戻る。
    await _swipeHorizontally(tester, find.text('移動先1'), left: false);
    expect(find.text('並び替えモード'), findsOneWidget);
    expect(_textDx(tester, '移動元1'), greaterThanOrEqualTo(0));
    expect(_textDx(tester, '移動元1'), lessThan(_screenWidth));
    expect(_textDx(tester, '移動先1'), greaterThanOrEqualTo(_screenWidth));
  });

  testWidgets('リスト: 並び替えモードでカードを持たずに横スワイプすると前後のタブへ移動する',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);
    expect(find.text('並び替えモード'), findsOneWidget);

    // 左スワイプで次のタブへ移動する。
    await _swipeHorizontally(tester, find.text('移動元1'), left: true);
    expect(find.text('並び替えモード'), findsOneWidget);
    expect(_textDx(tester, '移動先1'), greaterThanOrEqualTo(0));
    expect(_textDx(tester, '移動先1'), lessThan(_screenWidth));
    expect(_textDx(tester, '移動元1'), lessThan(0));

    // 右スワイプで前のタブへ戻る。
    await _swipeHorizontally(tester, find.text('移動先1'), left: false);
    expect(find.text('並び替えモード'), findsOneWidget);
    expect(_textDx(tester, '移動元1'), greaterThanOrEqualTo(0));
    expect(_textDx(tester, '移動元1'), lessThan(_screenWidth));
    expect(_textDx(tester, '移動先1'), greaterThanOrEqualTo(_screenWidth));
  });

  testWidgets('グリッド: 右端に留まると右のタブへ切り替わり、そのままドロップで移動できる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    expect(find.byType(KifGridItem), findsWidgets);

    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(kifDao.kifsByTab[1]!.any((kif) => kif.title == '棋譜A'), isFalse);
    expect(kifDao.kifsByTab[2]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(find.text('棋譜A'), findsOneWidget);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブB』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('リスト: 右端に留まると右のタブへ切り替わり、そのままドロップで移動できる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    expect(find.byType(KifListItem), findsWidgets);

    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(kifDao.kifsByTab[1]!.any((kif) => kif.title == '棋譜A'), isFalse);
    expect(kifDao.kifsByTab[2]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(find.text('棋譜A'), findsOneWidget);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブB』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 左端に留まると左のタブへ切り替わり、そのままドロップで移動できる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao({
      1: <KifEntity>[],
      2: [
        _kif(id: 21, tabId: 2, order: 0, title: '棋譜A'),
        _kif(id: 22, tabId: 2, order: 1, title: '棋譜B'),
      ],
    });
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    // 最初のタブから左へは戻れないため、タブBを開いてから並び替えを始める。
    await tester.tap(find.text('タブB'));
    await tester.pumpAndSettle();
    await _enterSortMode(tester);
    expect(find.byType(KifGridItem), findsWidgets);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: false),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(kifDao.kifsByTab[2]!.any((kif) => kif.title == '棋譜A'), isFalse);
    expect(kifDao.kifsByTab[1]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(find.text('棋譜A'), findsOneWidget);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブA』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 右端に留まり続けると複数のタブを順に送れる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao({
      1: [
        _kif(id: 11, tabId: 1, order: 0, title: '棋譜A'),
        _kif(id: 12, tabId: 1, order: 1, title: '棋譜B'),
      ],
      2: <KifEntity>[],
      3: <KifEntity>[],
    });
    await _pumpHomePage(tester, _FakeTabDao(_tabs(count: 3)), kifDao);
    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
      switches: 2,
    );

    await gesture.up();
    await tester.pumpAndSettle();

    expect(kifDao.kifsByTab[1]!.any((kif) => kif.title == '棋譜A'), isFalse);
    expect(kifDao.kifsByTab[2]!, isEmpty);
    expect(kifDao.kifsByTab[3]!.any((kif) => kif.title == '棋譜A'), isTrue);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブC』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 1件だけのタブから端ゾーンで切り替えてドロップしても浮遊表示が残らない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao({
      1: [_kif(id: 11, tabId: 1, order: 0, title: '棋譜A')],
      2: <KifEntity>[],
    });
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    // 元タブが空になっても、ドロップ後に浮遊表示が残っていないこと。
    expect(kifDao.kifsByTab[1]!, isEmpty);
    expect(kifDao.kifsByTab[2]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(find.text('棋譜A'), findsOneWidget);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブB』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('リスト: 1件だけのタブから端ゾーンで切り替えてドロップしても浮遊表示が残らない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    final kifDao = _FakeKifDao({
      1: [_kif(id: 11, tabId: 1, order: 0, title: '棋譜A')],
      2: <KifEntity>[],
    });
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    // 元タブが空になっても、ドロップ後に浮遊表示が残っていないこと。
    expect(kifDao.kifsByTab[1]!, isEmpty);
    expect(kifDao.kifsByTab[2]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(find.text('棋譜A'), findsOneWidget);
    // タブ切り替え・移動確定時にスナックバーは表示しない。
    expect(find.text('『タブB』へ移動しました'), findsNothing);

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 端ゾーンで切り替えた後にドラッグをキャンセルしても浮遊表示が残らない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao({
      1: [_kif(id: 11, tabId: 1, order: 0, title: '棋譜A')],
      2: <KifEntity>[],
    });
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);

    final card = find.text('棋譜A');
    final gesture = await _startLongPressDrag(tester, card);
    await _hoverAtEdge(
      tester,
      gesture,
      _edgePosition(tester, card, right: true),
    );
    await gesture.cancel();
    await tester.pumpAndSettle();

    // キャンセルなので移動していない。
    expect(kifDao.kifsByTab[1]!.any((kif) => kif.title == '棋譜A'), isTrue);
    expect(kifDao.kifsByTab[2]!, isEmpty);

    // 元のタブへ戻したときに浮遊表示が重複していないこと。
    await tester.tap(find.text('タブA'));
    await tester.pumpAndSettle();
    expect(find.text('棋譜A'), findsOneWidget);
  });

  testWidgets('グリッド: 端ゾーンで切り替えた先のカード間で挿入フィードバックが出て、その位置にドロップできる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _dragIntoGapOnTargetTab(tester, kifDao, isGrid: true);
  });

  testWidgets('リスト: 端ゾーンで切り替えた先のカード間で挿入フィードバックが出て、その位置にドロップできる',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _dragIntoGapOnTargetTab(tester, kifDao, isGrid: false);
  });

  testWidgets('グリッド: 端ゾーンに入らない同一タブ内の並び替えではタブが切り替わらない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterSortMode(tester);
    await _reorderWithinTab(tester);

    expect(kifDao.lastSavedOrder, isNotNull);
    final titles = kifDao.lastSavedOrder!.map((kif) => kif.title).toList();
    expect(titles.toSet(), {'棋譜A', '棋譜B', '棋譜C'});
    expect(titles, isNot(equals(['棋譜A', '棋譜B', '棋譜C'])));
    // タブ移動は起きていない。
    expect(kifDao.kifsByTab[2]!, isEmpty);

    await _drainSnackbar(tester);
  });

  testWidgets('リスト: 端ゾーンに入らない同一タブ内の並び替えではタブが切り替わらない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);

    await _enterSortMode(tester);
    await _reorderWithinTab(tester);

    expect(kifDao.lastSavedOrder, isNotNull);
    final titles = kifDao.lastSavedOrder!.map((kif) => kif.title).toList();
    expect(titles.toSet(), {'棋譜A', '棋譜B', '棋譜C'});
    expect(titles, isNot(equals(['棋譜A', '棋譜B', '棋譜C'])));
    expect(kifDao.kifsByTab[2]!, isEmpty);

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 並び替えの確定時に一覧を再読み込みしない',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'grid'));
    final kifDao = _FakeKifDao(_kifs());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);

    final start = tester.getCenter(find.text('棋譜A'));
    final target = tester.getCenter(find.text('棋譜C'));
    final gesture = await _startLongPressDrag(tester, find.text('棋譜A'));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(Offset.lerp(start, target, i / 10)!);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    // 確定前の表示位置と一覧の再取得回数を覚えておく。
    final rectsBeforeSave = {
      for (final title in ['棋譜A', '棋譜B', '棋譜C'])
        title: tester.getRect(find.text(title)),
    };
    final callsBeforeSave = kifDao.getKifsByTabCallCount;

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // 確定時に一覧を DB から読み直さない（再構築による点滅を防ぐ）。
    expect(kifDao.getKifsByTabCallCount, callsBeforeSave);
    // 並び順は永続化され、表示中の内容と位置も変わらない。
    expect(kifDao.lastSavedOrder, isNotNull);
    expect(
      kifDao.lastSavedOrder!.map((kif) => kif.title).toList(),
      isNot(equals(['棋譜A', '棋譜B', '棋譜C'])),
    );
    for (final entry in rectsBeforeSave.entries) {
      expect(tester.getRect(find.text(entry.key)), entry.value);
    }

    await _drainSnackbar(tester);
  });

  testWidgets('グリッド: 切り替え先の既存カードと同じ位置では既存カードが優先される',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _dragOntoExistingCard(tester, kifDao, isGrid: true);
  });

  testWidgets('リスト: 切り替え先の既存カードと同じ位置では既存カードが優先される',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _dragOntoExistingCard(tester, kifDao, isGrid: false);
  });

  testWidgets('リスト: 端ゾーンでタブを切り替えた後もドラッグ中のカードがポインタの横座標に追随する',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
    await tester.runAsync(() => AppSettings().set('homeViewMode', 'list'));
    final kifDao = _FakeKifDao(_kifsWithTargets());
    await _pumpHomePage(tester, _FakeTabDao(_tabs()), kifDao);
    await _enterSortMode(tester);

    final source = find.text('移動元1');
    final startPointer = tester.getCenter(source);
    final gesture = await _startLongPressDrag(tester, source);

    final dragProxy = find.byKey(const ValueKey('sort_drag_proxy'));
    expect(dragProxy, findsOneWidget);
    final proxyStart = tester.getCenter(dragProxy);

    // 右端ゾーンへ移動してタブを切り替える。
    final edge = _edgePosition(tester, source, right: true);
    await _hoverAtEdge(tester, gesture, edge);
    expect(find.text('移動先1'), findsOneWidget);

    // タブ切り替えをまたいでも、カードはポインタの横移動分だけ動いている。
    final proxyAfterSwitch = tester.getCenter(dragProxy);
    expect(
      proxyAfterSwitch.dx - proxyStart.dx,
      closeTo(edge.dx - startPointer.dx, 1.0),
    );

    // 切り替え先のタブ上で横へ動かしても、カードがポインタに追随する。
    final target = Offset(120, edge.dy);
    await gesture.moveTo(target);
    await tester.pump();
    final proxyAfterMove = tester.getCenter(dragProxy);
    expect(
      proxyAfterMove.dx - proxyStart.dx,
      closeTo(target.dx - startPointer.dx, 1.0),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    await _drainSnackbar(tester);
  });
}
