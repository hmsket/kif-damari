import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/widgets/kif_form_content.dart';

class _SubmittedDetail {
  String? value;
}

Future<_SubmittedDetail> _pumpForm(
  WidgetTester tester,
  String detail,
) async {
  final submitted = _SubmittedDetail();

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: KifFormContent(
          initialKif: KifEntity(
            tabId: 1,
            kifId: 1,
            title: 'テスト棋譜',
            detail: detail,
            kifOrder: 0,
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
            submitted.value = detail;
          },
        ),
      ),
    ),
  );

  return submitted;
}

TextField _detailField(WidgetTester tester) {
  return tester.widgetList<TextField>(find.byType(TextField)).firstWhere(
        (field) => field.minLines == 3,
      );
}

void main() {
  testWidgets('詳細フィールドは最大4行で表示される', (tester) async {
    await _pumpForm(tester, '1行目\n2行目\n3行目\n4行目\n5行目');

    final field = _detailField(tester);
    expect(field.maxLines, 4);
    expect(field.controller!.text, '1行目\n2行目\n3行目\n4行目\n5行目');
  });

  testWidgets('5行以上の詳細も入力して保存できる', (tester) async {
    final submitted = await _pumpForm(tester, '');

    final text = '1行目\n2行目\n3行目\n4行目\n5行目\n6行目';
    await tester.enterText(find.byType(TextField).last, text);
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();

    expect(submitted.value, text);
  });
}
