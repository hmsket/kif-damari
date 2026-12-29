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
  _FakeKifDao(this.kifs);

  final List<KifEntity> kifs;

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => List.of(kifs);

  @override
  Future<void> deleteKifs(List<int> ids) async {
    kifs.removeWhere((kif) => ids.contains(kif.id));
  }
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

/// ホーム画面を、戻る操作で閉じられる（＝別画面の上に積まれた）状態で表示する。
Future<void> _pumpHomePage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => HomePage(
                    tabDao: _FakeTabDao(),
                    kifDao: _FakeKifDao(_kifs()),
                    useGoogleFonts: false,
                  ),
                ),
              );
            },
            child: const Text('ホームを開く'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('ホームを開く'));
  await tester.pumpAndSettle();
  expect(find.byType(HomePage), findsOneWidget);
}

Future<void> _pressSystemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

Future<void> _enterEditMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  expect(find.text('編集モード'), findsOneWidget);
}

Future<void> _enterSortMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('並び替え'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を並び替え'));
  await tester.pumpAndSettle();
  expect(find.text('並び替えモード'), findsOneWidget);
}

Future<void> _enterDeleteMode(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('削除'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('棋譜を削除する'));
  await tester.pumpAndSettle();
  expect(find.text('削除モード'), findsOneWidget);
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_back_mode_test');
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

  testWidgets('編集モードで戻るボタンを押すとモードだけ解除される', (tester) async {
    await _pumpHomePage(tester);
    await _enterEditMode(tester);

    await _pressSystemBack(tester);

    expect(find.text('編集モード'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('並び替えモードで戻るボタンを押すとモードだけ解除される', (tester) async {
    await _pumpHomePage(tester);
    await _enterSortMode(tester);

    await _pressSystemBack(tester);

    expect(find.text('並び替えモード'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('削除モードで戻るボタンを押すとモードだけ解除され選択もクリアされる', (tester) async {
    await _pumpHomePage(tester);
    await _enterDeleteMode(tester);

    await tester.tap(find.text('棋譜A'));
    await tester.pumpAndSettle();
    expect(find.text('1件を削除する'), findsOneWidget);

    await _pressSystemBack(tester);

    expect(find.text('削除モード'), findsNothing);
    expect(find.textContaining('件を削除'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);

    await _enterDeleteMode(tester);
    final checkbox = tester.widget<Checkbox>(find.descendant(
      of: find.byKey(const ValueKey('list_11')),
      matching: find.byType(Checkbox),
    ));
    expect(checkbox.value, isFalse);
  });

  testWidgets('通常モードで戻るボタンを押すと従来どおり画面が閉じる', (tester) async {
    await _pumpHomePage(tester);

    await _pressSystemBack(tester);

    expect(find.byType(HomePage), findsNothing);
    expect(find.text('ホームを開く'), findsOneWidget);
  });
}
