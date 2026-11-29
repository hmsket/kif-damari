import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/kif_viewer_page.dart';

final KifEntity _kif = KifEntity(
  tabId: 1,
  kifId: 1,
  title: 'テスト棋譜',
  kifOrder: 0,
);

Future<void> _pumpViewer(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigatorKey,
) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => KifViewerPage(kifEntity: _kif),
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

Finder get _openSidebar => find.byWidgetPredicate(
      (widget) => widget is AnimatedPositioned && widget.right == 0,
    );

Finder get _closedSidebar => find.byWidgetPredicate(
      (widget) => widget is AnimatedPositioned && widget.right != 0,
    );

void main() {
  testWidgets('サイドバー表示中の戻るはサイドバーだけを閉じる', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await _pumpViewer(tester, navigatorKey);
    expect(find.byType(KifViewerPage), findsOneWidget);

    await tester.tap(find.text('0手目').first);
    await tester.pumpAndSettle();
    expect(_openSidebar, findsOneWidget);

    await navigatorKey.currentState!.maybePop();
    await tester.pumpAndSettle();

    expect(find.byType(KifViewerPage), findsOneWidget);
    expect(_openSidebar, findsNothing);
    expect(_closedSidebar, findsOneWidget);
  });

  testWidgets('サイドバー非表示時の戻るは従来どおり前の画面へ戻る', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await _pumpViewer(tester, navigatorKey);
    expect(find.byType(KifViewerPage), findsOneWidget);
    expect(_closedSidebar, findsOneWidget);

    await navigatorKey.currentState!.maybePop();
    await tester.pumpAndSettle();

    expect(find.byType(KifViewerPage), findsNothing);
    expect(find.text('開く'), findsOneWidget);
  });
}
