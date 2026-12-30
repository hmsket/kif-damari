import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/snackbars/app_snackbar_card.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';

void main() {
  testWidgets('成功スナックバーはアイコン付きの角丸フローティングカードで表示される', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () =>
                    ShowSuccessSnackbar.show(context, '並び順を更新しました'),
                child: const Text('表示'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('表示'));
    await tester.pump();

    expect(find.text('並び順を更新しました'), findsOneWidget);
    expect(find.byType(AppSnackBarCard), findsOneWidget);
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(AppSnackBarCard),
        matching: find.byIcon(Icons.check),
      ),
    );
    expect(icon.color, AppSnackBarCard.successIconColor);

    final container = tester.widget<Container>(
      find.byKey(const ValueKey('app_snackbar_card')),
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppSnackBarCard.backgroundColor);
    expect(
      decoration.borderRadius,
      BorderRadius.circular(AppSnackBarCard.borderRadius),
    );

    final cardRect = tester.getRect(find.byType(AppSnackBarCard));
    expect(cardRect.center.dx, closeTo(400, 1));
    expect(cardRect.width, lessThan(800));

    // タイマーを消化してスナックバーを閉じる。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(AppSnackBarCard), findsNothing);
  });
}
