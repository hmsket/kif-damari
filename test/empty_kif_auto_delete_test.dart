import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/kif_editor_page.dart';

class _FakeKifDao extends KifDao {
  final List<(int, int)> deleted = [];

  @override
  Future<int> deleteKif(int tabId, int kifId) async {
    deleted.add((tabId, kifId));
    return 1;
  }

  @override
  Future<void> updateKif(KifEntity kif) async {}
}

KifEntity _newKif() => KifEntity(
      id: 5,
      tabId: 2,
      kifId: 3,
      title: 'test',
      kifOrder: 0,
      kifPath: '',
    );

Future<void> _pumpEditor(
  WidgetTester tester, {
  required KifEntity kif,
  required _FakeKifDao dao,
}) async {
  tester.view.physicalSize = const Size(390, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => KifEditorPage(
                      kifEntity: kif,
                      isNewlyCreated: true,
                      kifDao: dao,
                    ),
                  ),
                );
              },
              child: const Text('開く'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('開く'));
  await tester.pumpAndSettle();
}

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_empty_kif_test');
    Hive.init(hiveDir.path);
    await Hive.openBox('settings_box');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  testWidgets('新規作成直後に何もせず戻ると空の棋譜カードを削除する', (tester) async {
    final dao = _FakeKifDao();
    await _pumpEditor(tester, kif: _newKif(), dao: dao);

    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.arrow_back));
    });
    await tester.pumpAndSettle();

    expect(find.byType(KifEditorPage), findsNothing);
    expect(dao.deleted, [(2, 3)]);
  });

  testWidgets('入力途中で戻ると確認を表示し、破棄しても自動削除しない', (tester) async {
    final dao = _FakeKifDao();
    await _pumpEditor(tester, kif: _newKif(), dao: dao);

    await tester.tap(find.text('▲先手').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'テスト');
    await tester.tap(find.text('変更'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('未保存の変更があります'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('破棄して閉じる'));
    });
    await tester.pumpAndSettle();

    expect(find.byType(KifEditorPage), findsNothing);
    expect(dao.deleted, isEmpty);
  });
}
