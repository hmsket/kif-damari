import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/kif_editor_page.dart';

void main() {
  late Directory hiveDir;
  late Box<dynamic> settingsBox;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_header_hint_test');
    Hive.init(hiveDir.path);
    settingsBox = await Hive.openBox<dynamic>('settings_box');
  });

  setUp(() async {
    await settingsBox.clear();
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  Future<void> pumpEditor(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KifEditorPage(
          key: UniqueKey(),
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
  }

  testWidgets('初回だけヘッダーアイコンのヒントが表示され、タップで消えて以降は出ない', (tester) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpEditor(tester);

    expect(find.text('ファイル'), findsOneWidget);
    expect(find.text('貼り付け'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);

    final folderCenter = tester.getCenter(find.byIcon(Icons.folder_open));
    final pasteCenter = tester.getCenter(find.byIcon(Icons.content_paste));
    final saveCenter = tester.getCenter(find.byIcon(Icons.save));

    await tester.runAsync(() async {
      await tester.tap(find.text('保存済み'));
    });
    await tester.pump();

    expect(find.text('ファイル'), findsNothing);
    expect(find.text('貼り付け'), findsNothing);
    expect(find.text('保存'), findsNothing);
    expect(tester.getCenter(find.byIcon(Icons.folder_open)), folderCenter);
    expect(tester.getCenter(find.byIcon(Icons.content_paste)), pasteCenter);
    expect(tester.getCenter(find.byIcon(Icons.save)), saveCenter);
    expect(settingsBox.get('editorHeaderHintShown'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpEditor(tester);

    expect(find.text('ファイル'), findsNothing);
    expect(find.text('貼り付け'), findsNothing);
    expect(find.text('保存'), findsNothing);
  });
}
