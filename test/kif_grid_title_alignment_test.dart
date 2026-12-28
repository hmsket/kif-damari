import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';

KifEntity _kif({String? detail, int color = 0xFFFFFFFF}) {
  return KifEntity(
    id: 1,
    tabId: 1,
    kifId: 1,
    title: 'テスト棋譜',
    detail: detail,
    kifOrder: 1,
    kifPath: '/app/Kifdamari/1000.kif',
    color: color,
  );
}

void main() {
  setUpAll(() async {
    Hive.init(
      Directory.systemTemp.createTempSync('kifdamari_grid_alignment_test').path,
    );
    await Hive.openBox('settings_box');
  });

  testWidgets('盤タイルカードのタイトル・詳細が内側の余白に揃い、詳細は1行目だけ表示する', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              height: 239,
              child: KifGridItem(
                kif: _kif(detail: '対局者：先手 vs 後手\n棋戦：テスト対局'),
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

    final cardRect = tester.getRect(find.byKey(const ValueKey('kif_card_1')));
    final cardContainer = tester.widget<Container>(
      find.byKey(const ValueKey('kif_card_1')),
    );
    // 盤面側には枠を付けず、盤の下のキャプション部分だけに枠を付ける。
    expect(cardContainer.foregroundDecoration, isNull);
    final cardDecoration = cardContainer.decoration! as BoxDecoration;
    expect(
      cardDecoration.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(10)),
    );
    final captionContainer = tester.widget<Container>(
      find.byKey(const ValueKey('kif_caption_1')),
    );
    final captionDecoration =
        captionContainer.foregroundDecoration! as BoxDecoration;
    expect(
      captionDecoration.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(10)),
    );
    final captionBorder = captionDecoration.border! as Border;
    final expectedLineWidth = KifGridItem.boardLineWidthFor(180);
    // 上辺は盤の下辺に接しているため枠線なし。左右・下辺のみ。
    expect(captionBorder.top.style, BorderStyle.none);
    expect(captionBorder.left.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.left.color, const Color(0xFFD2D2D7));
    expect(captionBorder.right.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.right.color, const Color(0xFFD2D2D7));
    expect(captionBorder.bottom.width, moreOrLessEquals(expectedLineWidth, epsilon: 0.001));
    expect(captionBorder.bottom.color, const Color(0xFFD2D2D7));

    final boardRect = tester.getRect(find.byKey(const ValueKey('board_1')));
    final captionRect = tester.getRect(find.byKey(const ValueKey('kif_caption_1')));
    expect(boardRect.width, moreOrLessEquals(180, epsilon: 0.01));
    expect(boardRect.height, moreOrLessEquals(180, epsilon: 0.01));
    expect(boardRect.left, moreOrLessEquals(cardRect.left, epsilon: 0.01));
    expect(boardRect.top, moreOrLessEquals(cardRect.top, epsilon: 0.01));
    expect(captionRect.left, moreOrLessEquals(boardRect.left, epsilon: 0.01));
    expect(captionRect.right, moreOrLessEquals(boardRect.right, epsilon: 0.01));
    expect(captionRect.top, moreOrLessEquals(boardRect.bottom, epsilon: 0.01));

    final titleFinder = find.text('テスト棋譜');
    final titleRect = tester.getRect(titleFinder);
    expect(titleRect.left, moreOrLessEquals(cardRect.left + 12, epsilon: 0.01));
    expect(titleRect.right, moreOrLessEquals(cardRect.right - 12, epsilon: 0.01));
    expect(titleRect.top, moreOrLessEquals(boardRect.bottom + 10, epsilon: 0.01));

    final title = tester.widget<Text>(titleFinder);
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    expect(title.textAlign, TextAlign.left);
    expect(title.style!.fontWeight, FontWeight.bold);
    expect(title.style!.color, const Color(0xFF1D1D1F));

    final detailFinder = find.text('対局者：先手 vs 後手');
    final detailRect = tester.getRect(detailFinder);
    expect(detailRect.left, moreOrLessEquals(cardRect.left + 12, epsilon: 0.01));
    expect(detailRect.right, moreOrLessEquals(cardRect.right - 12, epsilon: 0.01));
    expect(find.text('棋戦：テスト対局'), findsNothing);

    final detail = tester.widget<Text>(detailFinder);
    expect(detail.maxLines, 1);
    expect(detail.overflow, TextOverflow.ellipsis);
    expect(detail.style!.color, const Color(0xFF6E6E73));
    expect(detail.style!.fontSize!, lessThan(title.style!.fontSize!));
  });

  testWidgets('詳細が空でも詳細行を残してタイルの高さを揃える', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 150,
                height: 209,
                child: KifGridItem(
                  key: const ValueKey('with_detail'),
                  kif: _kif(detail: '先手 vs 後手'),
                  mode: AppMode.normal,
                  onRefresh: () {},
                ),
              ),
              SizedBox(
                width: 150,
                height: 209,
                child: KifGridItem(
                  key: const ValueKey('without_detail'),
                  kif: _kif(detail: ''),
                  mode: AppMode.normal,
                  onRefresh: () {},
                ),
              ),
            ],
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

    final withDetail = tester.getRect(
      find.byKey(const ValueKey('with_detail')),
    );
    final withoutDetail = tester.getRect(
      find.byKey(const ValueKey('without_detail')),
    );
    expect(withDetail.height, moreOrLessEquals(withoutDetail.height, epsilon: 0.01));

    final detailRows = find.descendant(
      of: find.byKey(const ValueKey('without_detail')),
      matching: find.byType(Text),
    );
    expect(detailRows, findsNWidgets(2));
  });

  testWidgets('盤の下のキャプション背景に棋譜のcolorが反映される', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              height: 239,
              child: KifGridItem(
                kif: _kif(color: 0xFFF7D6D3),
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

    final caption = tester.widget<Container>(
      find.byKey(const ValueKey('kif_caption_1')),
    );
    expect(caption.color, const Color(0xFFF7D6D3));
  });
}
