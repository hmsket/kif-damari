import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/dialogs/comment_edit_dialog.dart';

void main() {
  Future<void> openAndEnterText(WidgetTester tester, String text) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), text);
  }

  testWidgets('コメント編集シートには「閉じる」ボタンがあり、×ボタンはない', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showCommentEditDialog(context, ''),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('コメント編集'), findsOneWidget);
    expect(find.text('閉じる'), findsOneWidget);
    expect(find.text('決定'), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('「閉じる」ボタンで閉じると、その時点のテキストが返る', (tester) async {
    List<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showCommentEditDialog(context, '');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await openAndEnterText(tester, 'line1\nline2');
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    expect(find.text('コメント編集'), findsNothing);
    expect(result, <String>['line1', 'line2']);
  });

  testWidgets('バリアタップで閉じても、その時点のテキストが返る', (tester) async {
    List<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showCommentEditDialog(context, '');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await openAndEnterText(tester, 'line1\nline2');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('コメント編集'), findsNothing);
    expect(result, <String>['line1', 'line2']);
  });

  testWidgets('下スワイプで閉じても、その時点のテキストが返る', (tester) async {
    List<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showCommentEditDialog(context, '');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await openAndEnterText(tester, 'line1\nline2');
    await tester.drag(find.text('コメント編集'), const Offset(0, 200));
    await tester.pumpAndSettle();

    expect(find.text('コメント編集'), findsNothing);
    expect(result, <String>['line1', 'line2']);
  });

  testWidgets('戻るボタンで閉じても、その時点のテキストが返る', (tester) async {
    List<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showCommentEditDialog(context, '');
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await openAndEnterText(tester, 'line1\nline2');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('コメント編集'), findsNothing);
    expect(result, <String>['line1', 'line2']);
  });
}
