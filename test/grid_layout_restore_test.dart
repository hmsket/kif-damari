import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';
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

  testWidgets('縦向きスマホの盤タイルは2列・外側余白16・列間10・行間16で並ぶ',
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
    expect(gridView.padding, const EdgeInsets.all(16));

    final delegate = gridView.gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    expect(delegate.mainAxisSpacing, 16);
    expect(delegate.crossAxisSpacing, 10);
    expect(
      delegate.mainAxisExtent,
      moreOrLessEquals(179 + 59, epsilon: 0.01),
    );

    final card = find.byKey(const ValueKey('grid_1'));
    final cardRect = tester.getRect(card);
    expect(cardRect.width, moreOrLessEquals(179, epsilon: 0.01));
    expect(cardRect.height, moreOrLessEquals(238, epsilon: 0.01));

    // 盤サムネイルは余白を切り落としてタイル幅いっぱいの正方形にし、
    // カードは盤の下のキャプション部分だけに枠線をもつ。
    final thumbnailRect = tester.getRect(
      find.byKey(const ValueKey('board_1')),
    );
    expect(thumbnailRect.width, moreOrLessEquals(179, epsilon: 0.01));
    expect(thumbnailRect.height, moreOrLessEquals(179, epsilon: 0.01));
    expect(thumbnailRect.left, moreOrLessEquals(cardRect.left, epsilon: 0.01));
    expect(thumbnailRect.top, moreOrLessEquals(cardRect.top, epsilon: 0.01));

    final caption = tester.getRect(find.byKey(const ValueKey('kif_caption_1')));
    expect(caption.top, moreOrLessEquals(thumbnailRect.bottom, epsilon: 0.01));
    expect(caption.left, moreOrLessEquals(thumbnailRect.left, epsilon: 0.01));
    expect(caption.right, moreOrLessEquals(thumbnailRect.right, epsilon: 0.01));
    expect(caption.height, moreOrLessEquals(59, epsilon: 0.01));

    final cardContainer = tester.widget<Container>(
      find.byKey(const ValueKey('kif_card_1')),
    );
    expect(cardContainer.foregroundDecoration, isNull);
    final cardDecoration =
        cardContainer.decoration! as BoxDecoration;
    // 上は角丸にせず、下角だけ丸める。
    expect(
      cardDecoration.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(10)),
    );
    final captionContainer = tester.widget<Container>(
      find.byKey(const ValueKey('kif_caption_1')),
    );
    final captionDecoration =
        captionContainer.foregroundDecoration! as BoxDecoration;
    final captionBorder = captionDecoration.border! as Border;
    expect(captionDecoration.borderRadius, const BorderRadius.vertical(
      bottom: Radius.circular(10),
    ));
    final expectedLineWidth = KifGridItem.boardLineWidthFor(179);
    expect(captionBorder.top.style, BorderStyle.none);
    expect(captionBorder.left.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.left.color, const Color(0xFFD2D2D7));
    expect(captionBorder.right.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.right.color, const Color(0xFFD2D2D7));
    expect(captionBorder.bottom.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.bottom.color, const Color(0xFFD2D2D7));

    final title = find.descendant(
      of: card,
      matching: find.text('棋譜A'),
    );
    final titleRect = tester.getRect(title);
    expect(
      titleRect.left,
      moreOrLessEquals(cardRect.left + 12, epsilon: 0.01),
    );
    expect(
      titleRect.right,
      moreOrLessEquals(cardRect.right - 12, epsilon: 0.01),
    );
    expect(titleRect.top, greaterThan(thumbnailRect.bottom));

    final cardCenter = tester.getCenter(card).dx;
    expect(
      thumbnailRect.center.dx,
      moreOrLessEquals(cardCenter, epsilon: 0.01),
    );
  });
}
