import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/pages/setting_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';

class _FakeTabDao extends TabDao {
  @override
  Future<List<TabEntity>> getAllTabs() async => [
        TabEntity(id: 1, title: 'タブA', tabOrder: 0),
      ];
}

class _FakeKifDao extends KifDao {
  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => [];

  @override
  Future<void> updateAllKifOrders(List<KifEntity> kifs) async {}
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

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_header_test');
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
    await AppSettings().set('homeHeaderShowEdit', false);
    await AppSettings().set('homeHeaderShowSort', false);
    await AppSettings().set('homeHeaderShowDelete', false);
  });

  testWidgets('初期状態ではヘッダーが ≡ / ＋ / 検索 / ⋮ の4アイコンで、編集・並び替え・削除は⋮の中', (tester) async {
    await _pumpHomePage(tester);

    final appBar = find.byType(AppBar);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.menu)), findsOneWidget);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.add)), findsOneWidget);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.search)), findsOneWidget);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.more_vert)), findsOneWidget);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.edit_outlined)), findsNothing);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.swap_vert_outlined)), findsNothing);
    expect(find.descendant(of: appBar, matching: find.byIcon(Icons.delete_outlined)), findsNothing);

    final menuX = tester.getCenter(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
    ).dx;
    final addX = tester.getCenter(
      find.descendant(of: appBar, matching: find.byIcon(Icons.add)),
    ).dx;
    final searchX = tester.getCenter(
      find.descendant(of: appBar, matching: find.byIcon(Icons.search)),
    ).dx;
    final moreX = tester.getCenter(
      find.descendant(of: appBar, matching: find.byIcon(Icons.more_vert)),
    ).dx;
    expect(menuX, lessThan(addX));
    expect(addX, lessThan(searchX));
    expect(searchX, lessThan(moreX));

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('編集'), findsOneWidget);
    expect(find.text('並び替え'), findsOneWidget);
    expect(find.text('削除'), findsOneWidget);
  });

  testWidgets('⋮の並び替え・編集は直接モード遷移し、削除は子項目が展開する', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('編集'), findsOneWidget);
    expect(find.text('並び替え'), findsOneWidget);
    expect(find.text('削除'), findsOneWidget);
    expect(find.text('タブを並び替え'), findsNothing);
    expect(find.text('棋譜を並び替え'), findsNothing);

    // 「並び替え」で並び替えモードへ直接遷移する。
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    expect(find.text('並び替えモード'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // 編集も直接遷移する。
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('編集'));
    await tester.pumpAndSettle();
    expect(find.text('編集モード'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // 削除は従来どおり子項目が展開する。
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(find.text('タブを削除する'), findsOneWidget);
    expect(find.text('棋譜を削除する'), findsOneWidget);

    await tester.tap(find.text('棋譜を削除する'));
    await tester.pumpAndSettle();
    expect(find.text('削除モード'), findsOneWidget);
  });

  testWidgets('編集・並び替え・削除モードではハンバーガーメニューを表示しない', (tester) async {
    await _pumpHomePage(tester);
    final appBar = find.byType(AppBar);
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
      findsOneWidget,
    );

    // 編集モード
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('編集'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
      findsNothing,
    );
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    // 並び替えモード
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
      findsNothing,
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
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
      findsNothing,
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: appBar, matching: find.byIcon(Icons.menu)),
      findsOneWidget,
    );
  });

  testWidgets('設定画面のスイッチが即時反映され、再起動後も保持される', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SettingPage()));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('home_header_sort_switch')));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('home_header_delete_switch')));
    });
    await tester.pumpAndSettle();

    expect(AppSettings().showHomeHeaderSort, isTrue);
    expect(AppSettings().showHomeHeaderDelete, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpHomePage(tester);

    expect(find.byIcon(Icons.swap_vert_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outlined), findsOneWidget);
  });

  testWidgets('3つともONのときは⋮自体を表示しない', (tester) async {
    await tester.runAsync(() async {
      await AppSettings().set('homeHeaderShowEdit', true);
      await AppSettings().set('homeHeaderShowSort', true);
      await AppSettings().set('homeHeaderShowDelete', true);
    });
    await _pumpHomePage(tester);

    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.swap_vert_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outlined), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    final editX = tester.getCenter(find.byIcon(Icons.edit_outlined)).dx;
    final sortX = tester.getCenter(find.byIcon(Icons.swap_vert_outlined)).dx;
    final deleteX = tester.getCenter(find.byIcon(Icons.delete_outlined)).dx;
    expect(editX, lessThan(sortX));
    expect(sortX, lessThan(deleteX));
  });
}
