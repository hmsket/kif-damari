import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';

KifEntity _kif() {
  return KifEntity(
    id: 1,
    tabId: 1,
    kifId: 1,
    title: 'テスト棋譜',
    kifOrder: 1,
    kifPath: '/app/Kifdamari/1000.kif',
    color: 0xFFFFFFFF,
  );
}

void main() {
  setUpAll(() async {
    Hive.init(
      Directory.systemTemp.createTempSync('kifdamari_grid_alignment_test').path,
    );
    await Hive.openBox('settings_box');
  });

  testWidgets('グリッドカードのタイトルの端がサムネイルの端に揃い左寄せになる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              height: 220,
              child: KifGridItem(
                kif: _kif(),
                mode: AppMode.normal,
                onRefresh: () {},
              ),
            ),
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
    await tester.pump();

    final cardCenter = tester.getCenter(find.byType(Card)).dx;
    final thumbnailCenter = tester.getCenter(find.byType(Image)).dx;

    expect(thumbnailCenter, moreOrLessEquals(cardCenter, epsilon: 0.01));

    final cardRect = tester.getRect(find.byType(Card));
    final thumbnailRect = tester.getRect(find.byType(Image));
    final titleRect = tester.getRect(find.text('テスト棋譜'));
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
      titleRect.left,
      moreOrLessEquals(thumbnailRect.left, epsilon: 0.01),
    );
    expect(
      titleRect.right,
      moreOrLessEquals(thumbnailRect.right, epsilon: 0.01),
    );
    expect(
      tester.widget<Text>(find.text('テスト棋譜')).textAlign,
      TextAlign.left,
    );
  });
}
