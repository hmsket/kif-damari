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
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_sort_empty_test');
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

  testWidgets('棋譜0件のタブでも並び替えモードに入れる', (tester) async {
    await _pumpHomePage(tester);
    expect(find.text('棋譜を追加する'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    expect(find.text('棋譜を並び替え'), findsOneWidget);

    await tester.tap(find.text('棋譜を並び替え'));
    await tester.pumpAndSettle();

    expect(find.text('並び替えモード'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('棋譜0件の並び替えモードは空の表示のまま例外を出さない', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜を並び替え'));
    await tester.pumpAndSettle();

    expect(find.text('並び替えモード'), findsOneWidget);
    expect(find.text('棋譜を追加する'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('棋譜0件の並び替えモードを確定しても例外を出さない', (tester) async {
    await _pumpHomePage(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('並び替え'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('棋譜を並び替え'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('並び替えモード'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
