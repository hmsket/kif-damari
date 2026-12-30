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
import 'package:kifdamari/widgets/kif_list_widget.dart';
import 'package:kifdamari/widgets/sort_guide_badge.dart';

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

  @override
  Future<void> updateAllKifOrders(List<KifEntity> kifs) async {}
}

KifEntity _kif({
  required int id,
  required int order,
  required String title,
}) {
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

Future<void> _enterSortMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('並び替え'));
  await tester.pumpAndSettle();
  expect(find.text('並び替えモード'), findsOneWidget);
}

/// 並び替え確定時に表示される成功スナックバーのタイマーを消化する。
Future<void> _drainSnackbar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_sort_guide_test');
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

  testWidgets('並び替えモードでは淡い黄色の案内バッジが画面下部に表示される', (tester) async {
    await _pumpHomePage(tester);
    expect(find.byType(SortGuideBadge), findsNothing);

    await _enterSortMode(tester);

    expect(find.byType(SortGuideBadge), findsOneWidget);
    expect(find.text('タブ・棋譜を長押しして移動'), findsOneWidget);
    expect(find.text(SortGuideBadge.message), findsOneWidget);

    final badge = tester.widget<Container>(
      find.descendant(
        of: find.byType(SortGuideBadge),
        matching: find.byType(Container),
      ),
    );
    final decoration = badge.decoration! as BoxDecoration;
    expect(decoration.color, SortGuideBadge.backgroundColor);
    expect(decoration.color, Colors.yellow.shade50);
    expect(decoration.color, isNot(Colors.yellow.shade100));
    expect(decoration.borderRadius, BorderRadius.circular(24));

    final rect = tester.getRect(find.byType(SortGuideBadge));
    expect(rect.center.dx, closeTo(400 / 2, 1));
    expect(rect.bottom, greaterThan(800 - 80));

    // アイコンとテキストの間隔（16px）と、右端の余白が確保されている。
    final iconRect = tester.getRect(find.byIcon(Icons.touch_app_outlined));
    final textRect = tester.getRect(find.text(SortGuideBadge.message));
    expect(textRect.left - iconRect.right, closeTo(16, 0.5));
    expect(rect.right - textRect.right, greaterThanOrEqualTo(15.0));

    // バッジを包む領域もバッジ本体と同じ横幅で、左右に余分な領域がない。
    final overlaySize = tester.getSize(
      find.byKey(const ValueKey('sort_guide_badge_overlay')),
    );
    expect(overlaySize.width, SortGuideBadge.badgeWidth);
  });

  testWidgets('案内バッジは後ろのコンテンツに重なって表示される', (tester) async {
    await _pumpHomePage(tester);
    await _enterSortMode(tester);

    final badgeRect = tester.getRect(find.byType(SortGuideBadge));
    final listRect = tester.getRect(find.byType(KifListWidget).first);

    // 一覧の描画領域がバッジの後ろまで続き、バッジの左右には
    // 一覧の内容が見えていることを確認する。
    expect(badgeRect.top, lessThan(listRect.bottom));
    expect(listRect.left, lessThan(badgeRect.left));
    expect(listRect.right, greaterThan(badgeRect.right));
  });

  testWidgets('案内文言は1行に収まる', (tester) async {
    await _pumpHomePage(tester);
    await _enterSortMode(tester);

    final text = tester.widget<Text>(find.text(SortGuideBadge.message));
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);

    final badgeRect = tester.getRect(find.byType(SortGuideBadge));
    final textRect = tester.getRect(find.text(SortGuideBadge.message));
    expect(textRect.left, greaterThanOrEqualTo(badgeRect.left));
    expect(textRect.right, lessThanOrEqualTo(badgeRect.right));
  });

  testWidgets('並び替えモードを抜けると案内バッジが消える', (tester) async {
    await _pumpHomePage(tester);
    await _enterSortMode(tester);
    expect(find.byType(SortGuideBadge), findsOneWidget);

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    await _drainSnackbar(tester);

    expect(find.text('並び替えモード'), findsNothing);
    expect(find.byType(SortGuideBadge), findsNothing);
    expect(find.text(SortGuideBadge.message), findsNothing);
  });
}
