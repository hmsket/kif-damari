import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/kif_editor_page.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('kifdamari_game_info_test');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>('settings_box');
  });

  testWidgets('編集画面の⋮メニューから対局情報編集ダイアログを開ける', (tester) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: KifEditorPage(
          kifEntity: KifEntity(
            id: 1,
            tabId: 1,
            kifId: 1,
            title: 'test',
            kifOrder: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('対局情報を編集する'), findsOneWidget);

    await tester.tap(find.text('対局情報を編集する'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('項目名'), findsOneWidget);
    expect(find.text('値'), findsOneWidget);
    expect(find.text('行を追加'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
    expect(find.text('キャンセル'), findsOneWidget);
  });
}
