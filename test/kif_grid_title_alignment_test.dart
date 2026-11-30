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

  testWidgets('グリッドカードのタイトル左端がサムネイル左端に揃う', (tester) async {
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
    await tester.pump();

    final thumbnailLeft = tester.getTopLeft(find.byType(Image)).dx;
    final titleLeft = tester.getTopLeft(find.text('テスト棋譜')).dx;

    expect(thumbnailLeft, moreOrLessEquals(titleLeft, epsilon: 0.01));
  });
}
