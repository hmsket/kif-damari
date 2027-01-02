import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/widgets/kif_colors.dart';
import 'package:kifdamari/widgets/kif_form_content.dart';

class _Submitted {
  String? title;
  String? detail;
  int? color;
}

Future<_Submitted> _pumpForm(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final submitted = _Submitted();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: KifFormContent(
          initialKif: KifEntity(
            id: 1,
            tabId: 1,
            kifId: 1,
            title: '先手 vs 後手',
            detail: '棋戦：\n戦型：\n日時：',
            kifOrder: 0,
            color: 0xFFF7D6D3,
          ),
          confirmButtonText: '更新',
          errorMessage: null,
          onErrorMessageChanged: (_) {},
          onSubmit: ({
            required String title,
            required String detail,
            required String? kifPath,
            required int color,
          }) async {
            submitted.title = title;
            submitted.detail = detail;
            submitted.color = color;
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return submitted;
}

void main() {
  test('使用する色は画像に近い8色に絞られている', () {
    expect(
      KifColors.palette.map((data) => data['label']).toList(),
      ['white', 'red', 'orange', 'yellow', 'green', 'teal', 'blue', 'violet'],
    );
    expect(KifColors.palette.length, 8);
  });

  testWidgets('棋譜編集ダイアログは色スウォッチ8色のレイアウトで選択できる', (tester) async {
    final submitted = await _pumpForm(tester);

    expect(find.text('棋譜を編集'), findsOneWidget);
    expect(find.text('タイトル'), findsOneWidget);
    expect(find.text('詳細'), findsOneWidget);
    expect(find.text('色'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);

    final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(textFields.length, 2);
    expect(textFields[0].decoration!.labelText, 'タイトル');
    expect(textFields[1].decoration!.labelText, '詳細');

    for (final label in [
      'white',
      'red',
      'orange',
      'yellow',
      'green',
      'teal',
      'blue',
      'violet',
    ]) {
      expect(find.byKey(ValueKey('kif_color_$label')), findsOneWidget);
    }

    Finder checkIn(String label) => find.descendant(
          of: find.byKey(ValueKey('kif_color_$label')),
          matching: find.byIcon(Icons.check),
        );

    // 初期色の赤にチェックが付いている。
    expect(checkIn('red'), findsOneWidget);
    expect(checkIn('orange'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('kif_color_orange')));
    await tester.pump();
    expect(checkIn('orange'), findsOneWidget);
    expect(checkIn('red'), findsNothing);

    // ダイアログ上の色は少し濃く表示し、保存色は元の淡い色のままにする。
    final orangeFill = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byKey(const ValueKey('kif_color_orange')),
            matching: find.byType(Container),
          ),
        )
        .last;
    expect(
      (orangeFill.decoration! as BoxDecoration).color,
      const Color(0xFFFFCC80),
    );

    final cancelButton = find.widgetWithText(TextButton, 'キャンセル');
    final updateButton = find.widgetWithText(ElevatedButton, '更新');
    expect(cancelButton, findsOneWidget);
    expect(updateButton, findsOneWidget);
    expect(
      tester.getRect(cancelButton).right,
      lessThan(tester.getRect(updateButton).left),
    );

    await tester.tap(updateButton);
    await tester.pumpAndSettle();
    expect(submitted.title, '先手 vs 後手');
    expect(submitted.detail, '棋戦：\n戦型：\n日時：');
    expect(submitted.color, 0xFFFFE6C7);
  });
}
