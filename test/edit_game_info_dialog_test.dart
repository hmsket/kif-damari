import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kifdamari/dialogs/edit_game_info_dialog.dart';
import 'package:kifdamari/logic/kif_parser.dart';

class _ResultHolder {
  Map<String, String>? value;
}

Future<_ResultHolder> _openDialog(
  WidgetTester tester,
  Map<String, String> initialInfo,
) async {
  final holder = _ResultHolder();

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              holder.value = await showEditGameInfoDialog(context, initialInfo);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  return holder;
}

TextField _field(WidgetTester tester, String key) {
  return tester.widget<TextField>(find.byKey(ValueKey(key)));
}

void main() {
  testWidgets('項目名と値を編集し、行の追加・削除をして保存できる', (tester) async {
    final holder = await _openDialog(tester, <String, String>{
      '先手': '山田太郎',
      '後手': '佐藤花子',
      '独自項目': '未知の値',
    });

    expect(holder.value, isNull);
    expect(_field(tester, 'game-info-key-0').controller!.text, '先手');
    expect(_field(tester, 'game-info-value-0').controller!.text, '山田太郎');
    expect(_field(tester, 'game-info-key-2').controller!.text, '独自項目');

    await tester.enterText(
      find.byKey(const ValueKey('game-info-value-0')),
      '山田次郎',
    );
    await tester.enterText(
      find.byKey(const ValueKey('game-info-value-2')),
      '編集済みの値',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('game-info-key-3')),
      '新規項目',
    );
    await tester.enterText(
      find.byKey(const ValueKey('game-info-value-3')),
      '新しい値',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-delete-1')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNotNull);
    expect(holder.value!.keys.toList(), ['先手', '独自項目', '新規項目']);
    expect(holder.value!['先手'], '山田次郎');
    expect(holder.value!['独自項目'], '編集済みの値');
    expect(holder.value!['新規項目'], '新しい値');
    expect(holder.value!.containsKey('後手'), isFalse);
  });

  testWidgets(
    'キーボード表示中に行を追加すると追加行が見える位置までスクロールする',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(() {
        tester.view.reset();
        tester.view.resetViewInsets();
      });

      final initialInfo = <String, String>{
        for (var i = 0; i < 10; i++) '項目$i': '値$i',
      };
      await _openDialog(tester, initialInfo);

      await tester.tap(find.byKey(const ValueKey('game-info-add')));
      await tester.pumpAndSettle();

      final addedRow = find.byKey(const ValueKey('game-info-key-10'));
      expect(addedRow, findsOneWidget);

      final rowRect = tester.getRect(addedRow);
      final viewportRect = tester.getRect(find.byType(ListView));
      expect(rowRect.top, greaterThanOrEqualTo(viewportRect.top - 0.5));
      expect(rowRect.bottom, lessThanOrEqualTo(viewportRect.bottom + 0.5));
    },
  );

  testWidgets('既存行の項目名を他の項目名と一致させると保存できず重複が表示される', (tester) async {
    final holder = await _openDialog(tester, <String, String>{
      '先手': '山田太郎',
      '後手': '佐藤花子',
    });

    await tester.enterText(
      find.byKey(const ValueKey('game-info-key-0')),
      '後手',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNull);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('game-info-error')),
    );
    expect(error.data, contains('後手'));
    expect(error.data, isNot(contains('先手')));

    await tester.enterText(
      find.byKey(const ValueKey('game-info-key-0')),
      '先手',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNotNull);
    expect(holder.value!.keys.toList(), ['先手', '後手']);
  });

  testWidgets('追加した行の項目名が既存と重複すると保存できず重複が表示される', (tester) async {
    final holder = await _openDialog(tester, <String, String>{
      '先手': '山田太郎',
    });

    await tester.tap(find.byKey(const ValueKey('game-info-add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('game-info-key-1')),
      '先手',
    );
    await tester.enterText(
      find.byKey(const ValueKey('game-info-value-1')),
      '別の値',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNull);
    final error = tester.widget<Text>(
      find.byKey(const ValueKey('game-info-error')),
    );
    expect(error.data, contains('先手'));

    await tester.enterText(
      find.byKey(const ValueKey('game-info-key-1')),
      '新規項目',
    );

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNotNull);
    expect(holder.value!.keys.toList(), ['先手', '新規項目']);
  });

  testWidgets('空の項目名同士は重複とみなされない', (tester) async {
    final holder = await _openDialog(tester, <String, String>{
      '先手': '山田太郎',
    });

    await tester.tap(find.byKey(const ValueKey('game-info-add')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('game-info-add')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('game-info-save')));
    await tester.pumpAndSettle();

    expect(holder.value, isNotNull);
    expect(holder.value!.keys.toList(), ['先手']);
  });

  testWidgets('手合割の行は表示のみで編集も削除もできない', (tester) async {
    final holder = await _openDialog(tester, <String, String>{
      '手合割': '二枚落ち',
      '先手': '山田太郎',
    });

    final keyField = _field(tester, 'game-info-key-0');
    final valueField = _field(tester, 'game-info-value-0');
    expect(keyField.readOnly, isTrue);
    expect(valueField.readOnly, isTrue);
    expect(keyField.controller!.text, '手合割');
    expect(valueField.controller!.text, '二枚落ち');
    expect(
      find.byKey(const ValueKey('game-info-delete-0')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('game-info-cancel')));
    await tester.pumpAndSettle();

    expect(holder.value, isNull);
  });

  test('編集した対局情報は保存・再読み込みしても順序どおり保持され、未知の項目も消えない', () {
    const source = '''
先手：山田太郎
後手：佐藤花子
棋戦：テスト棋戦
独自項目：未知の値
手数----指手---------消費時間--
''';

    final tree = KifParser.decode(source);
    final edited = <String, String>{
      '先手': '山田次郎',
      '後手': '佐藤花子',
      '棋戦': 'テスト棋戦',
      '独自項目': '未知の値',
      '新規項目': '追加した値',
    };

    tree.info
      ..clear()
      ..addAll(edited);

    final encoded = KifParser.encode(tree);
    final redecoded = KifParser.decode(encoded);

    expect(redecoded.info, edited);
    expect(redecoded.info.keys.toList(), edited.keys.toList());
  });
}
