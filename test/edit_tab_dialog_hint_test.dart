import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/edit_tab_dialog.dart';

void main() {
  testWidgets('タブ名編集ダイアログのヒントが「タブ名を入力」になっている', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EditTabDialogContent(
            tab: TabEntity(id: 1, title: '', tabOrder: 0),
            onRefresh: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('タブ名を編集'), findsOneWidget);
    expect(find.text('タブ名を入力'), findsOneWidget);
    expect(find.text('例: 四間飛車'), findsNothing);
  });
}
