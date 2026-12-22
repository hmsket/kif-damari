import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/kif_list_widget.dart';

class _FakeKifDao extends KifDao {
  _FakeKifDao(this.kifs);

  final List<KifEntity> kifs;

  @override
  Future<List<KifEntity>> getKifsByTab(int tabId) async => List.of(kifs);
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

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('kifdamari_grid_restore_test');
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
    await AppSettings().set('homeViewMode', 'grid');
  });

  testWidgets('グリッド表示の余白とサムネイルサイズが調整後の値になっている',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KifListWidget(
            tabId: 1,
            mode: AppMode.normal,
            onRefresh: () {},
            kifDao: _FakeKifDao([
              _kif(id: 1, order: 0, title: '棋譜A'),
              _kif(id: 2, order: 1, title: '棋譜B'),
            ]),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/images/initial.png'),
        tester.element(find.byType(Scaffold)),
      );
    });
    await tester.pumpAndSettle();

    final gridView = tester.widget<GridView>(find.byType(GridView));
    expect(
      gridView.padding,
      const EdgeInsets.fromLTRB(12, 8, 12, 8),
    );

    final delegate =
        gridView.gridDelegate as SliverGridDelegateWithMaxCrossAxisExtent;
    expect(delegate.maxCrossAxisExtent, 200);
    expect(delegate.mainAxisSpacing, 10);
    expect(delegate.crossAxisSpacing, 10);
    expect(delegate.childAspectRatio, 0.905);

    final card = find.byKey(const ValueKey('grid_1'));

    final thumbnail = find.descendant(
      of: card,
      matching: find.byType(Image),
    );
    final cardRect = tester.getRect(card);
    final thumbnailRect = tester.getRect(thumbnail);
    final leftGap = thumbnailRect.left - cardRect.left;
    expect(
      thumbnailRect.top - cardRect.top,
      moreOrLessEquals(leftGap, epsilon: 0.01),
    );
    expect(
      cardRect.right - thumbnailRect.right,
      moreOrLessEquals(leftGap, epsilon: 0.01),
    );
    expect(
      thumbnailRect.width,
      moreOrLessEquals(thumbnailRect.height, epsilon: 0.01),
    );

    final title = find.descendant(
      of: card,
      matching: find.text('棋譜A'),
    );
    final titlePadding = tester
        .widget<Padding>(
          find.ancestor(of: title, matching: find.byType(Padding)).first,
        )
        .padding as EdgeInsets;
    expect(titlePadding.top, 0);
    expect(
      titlePadding.bottom,
      moreOrLessEquals(4 * 1.3, epsilon: 0.001),
    );
    expect(
      titlePadding.left,
      moreOrLessEquals(thumbnailRect.left - cardRect.left, epsilon: 0.01),
    );
    expect(
      titlePadding.right,
      moreOrLessEquals(cardRect.right - thumbnailRect.right, epsilon: 0.01),
    );

    final titleRect = tester.getRect(title);
    expect(
      titleRect.left,
      moreOrLessEquals(thumbnailRect.left, epsilon: 0.01),
    );
    expect(
      titleRect.right,
      moreOrLessEquals(thumbnailRect.right, epsilon: 0.01),
    );
    expect(
      tester.widget<Text>(title).textAlign,
      TextAlign.left,
    );

    final cardCenter = tester.getCenter(card).dx;
    expect(
      tester.getCenter(thumbnail).dx,
      moreOrLessEquals(cardCenter, epsilon: 0.01),
    );
  });
}
