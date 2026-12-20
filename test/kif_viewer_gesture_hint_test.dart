import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/kif_viewer_page.dart';

final KifEntity _kif = KifEntity(
  tabId: 1,
  kifId: 1,
  title: 'テスト棋譜',
  kifOrder: 0,
);

Future<void> _pumpViewer(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: KifViewerPage(kifEntity: _kif),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const boardHintKey = ValueKey('viewerBoardGestureHint');
  const dragHintKey = ValueKey('viewerDragGestureHint');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp(
      'kifdamari_viewer_hint_test',
    );
    Hive.init(dir.path);
    await Hive.openBox<dynamic>('settings_box');
  });

  setUp(() async {
    await Hive.box<dynamic>('settings_box').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  testWidgets('初回表示でヒントが出て、タップで消えて表示済みフラグが保存される', (tester) async {
    await _pumpViewer(tester);

    expect(find.byKey(boardHintKey), findsOneWidget);
    expect(find.text('右タップで進む／左タップで戻る'), findsOneWidget);
    expect(find.byKey(dragHintKey), findsOneWidget);
    expect(find.text('ドラッグで移動'), findsOneWidget);
    expect(
      Hive.box<dynamic>('settings_box').get('viewerGestureHintShown'),
      isNot(true),
    );

    await tester.runAsync(() async {
      await tester.tapAt(const Offset(200, 200));
    });
    await tester.pumpAndSettle();

    expect(find.byKey(boardHintKey), findsNothing);
    expect(find.byKey(dragHintKey), findsNothing);
    expect(find.text('右タップで進む／左タップで戻る'), findsNothing);
    expect(find.text('ドラッグで移動'), findsNothing);
    expect(
      Hive.box<dynamic>('settings_box').get('viewerGestureHintShown'),
      isTrue,
    );
  });

  testWidgets('表示済みなら二回目以降はヒントを表示しない', (tester) async {
    await tester.runAsync(() async {
      await Hive.box<dynamic>('settings_box').put(
        'viewerGestureHintShown',
        true,
      );
    });

    await _pumpViewer(tester);

    expect(find.byKey(boardHintKey), findsNothing);
    expect(find.byKey(dragHintKey), findsNothing);
    expect(find.text('右タップで進む／左タップで戻る'), findsNothing);
    expect(find.text('ドラッグで移動'), findsNothing);
  });
}
