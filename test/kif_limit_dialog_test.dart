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
  Future<List<KifEntity>> getKifsByTab(int tabId) async => const [];

  @override
  Future<int> getTotalKifCount() async => 1;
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

Future<void> _openLimitDialog(WidgetTester tester) async {
  await tester.tap(find.text('棋譜を追加する'));
  // 広告準備中のインジケーターはアニメーションし続けるため、
  // ダイアログ表示中は pumpAndSettle せず、表示アニメーション分だけ進める。
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text('棋譜上限数の拡張'), findsOneWidget);
}

/// ダイアログを閉じた後もメイン画面が表示され、操作を受け付けることを確認する。
Future<void> _expectHomePageIsInteractive(WidgetTester tester) async {
  expect(find.text('棋譜上限数の拡張'), findsNothing);
  expect(find.byType(HomePage), findsOneWidget);
  expect(find.text('タブA'), findsOneWidget);

  // 再度「棋譜を追加する」をタップできれば、バリアにタップを吸われていない。
  await _openLimitDialog(tester);
  await tester.tap(find.text('キャンセル'));
  await tester.pumpAndSettle();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_limit_dialog_test');
    Hive.init(hiveDir.path);
    await Hive.openBox('settings_box');
    await AppSettings().set('kifLimit', 1);
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  testWidgets('キャンセルしてもメイン画面が操作できる', (tester) async {
    await _pumpHomePage(tester);
    await _openLimitDialog(tester);

    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    await _expectHomePageIsInteractive(tester);
  });

  testWidgets('バリアタップで閉じてもメイン画面が操作できる', (tester) async {
    await _pumpHomePage(tester);
    await _openLimitDialog(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await _expectHomePageIsInteractive(tester);
  });

  testWidgets('端末の戻る操作で閉じてもメイン画面が操作できる', (tester) async {
    await _pumpHomePage(tester);
    await _openLimitDialog(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await _expectHomePageIsInteractive(tester);
  });
}
