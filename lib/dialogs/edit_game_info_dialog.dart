import 'package:flutter/material.dart';

/// KIF の対局情報（ヘッダ）を編集する大きなダイアログ。
///
/// 保存された場合は編集後の項目を挿入順（表示順）の Map で返す。
/// キャンセルされた場合は null を返す。
Future<Map<String, String>?> showEditGameInfoDialog(
  BuildContext context,
  Map<String, String> initialInfo,
) {
  return showDialog<Map<String, String>>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.sizeOf(context).height * 0.85,
          child: EditGameInfoDialogContent(initialInfo: initialInfo),
        ),
      );
    },
  );
}

class EditGameInfoDialogContent extends StatefulWidget {
  final Map<String, String> initialInfo;

  const EditGameInfoDialogContent({
    super.key,
    required this.initialInfo,
  });

  @override
  State<EditGameInfoDialogContent> createState() =>
      _EditGameInfoDialogContentState();
}

class _GameInfoRow {
  final int id;
  final TextEditingController keyController;
  final TextEditingController valueController;
  final bool isHandicap;

  _GameInfoRow({
    required this.id,
    required this.keyController,
    required this.valueController,
    required this.isHandicap,
  });

  void dispose() {
    keyController.dispose();
    valueController.dispose();
  }
}

class _EditGameInfoDialogContentState extends State<EditGameInfoDialogContent> {
  late final List<_GameInfoRow> _rows;
  int _nextRowId = 0;

  @override
  void initState() {
    super.initState();
    _rows = [
      for (final entry in widget.initialInfo.entries)
        _newRow(
          key: entry.key,
          value: entry.value,
          isHandicap: entry.key == '手合割',
        ),
    ];
  }

  _GameInfoRow _newRow({
    String key = '',
    String value = '',
    bool isHandicap = false,
  }) {
    return _GameInfoRow(
      id: _nextRowId++,
      keyController: TextEditingController(text: key),
      valueController: TextEditingController(text: value),
      isHandicap: isHandicap,
    );
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      _rows.add(_newRow());
    });
  }

  void _removeRow(_GameInfoRow row) {
    if (row.isHandicap) return;
    setState(() {
      _rows.remove(row);
      row.dispose();
    });
  }

  Map<String, String> _collectInfo() {
    final result = <String, String>{};
    for (final row in _rows) {
      final key = row.keyController.text.trim();
      if (key.isEmpty) continue;
      result[key] = row.valueController.text.trim();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  '対局情報を編集する',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                tooltip: '閉じる',
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 56, 4),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  '項目名',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  '値',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            itemCount: _rows.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final row = _rows[index];
              return _buildRow(row);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('game-info-add'),
              onPressed: _addRow,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('行を追加'),
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const ValueKey('game-info-cancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('キャンセル'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('game-info-save'),
                onPressed: () => Navigator.of(context).pop(_collectInfo()),
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRow(_GameInfoRow row) {
    final keyField = TextField(
      key: ValueKey('game-info-key-${row.id}'),
      controller: row.keyController,
      readOnly: row.isHandicap,
      decoration: InputDecoration(
        isDense: true,
        filled: row.isHandicap,
        fillColor: row.isHandicap ? Colors.grey.shade100 : null,
        border: const OutlineInputBorder(),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
    );

    final valueField = TextField(
      key: ValueKey('game-info-value-${row.id}'),
      controller: row.valueController,
      readOnly: row.isHandicap,
      decoration: InputDecoration(
        isDense: true,
        filled: row.isHandicap,
        fillColor: row.isHandicap ? Colors.grey.shade100 : null,
        border: const OutlineInputBorder(),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
    );

    return Row(
      children: [
        Expanded(flex: 2, child: keyField),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: valueField),
        SizedBox(
          width: 44,
          child: row.isHandicap
              ? const Icon(Icons.lock_outline, size: 20, color: Colors.grey)
              : IconButton(
                  key: ValueKey('game-info-delete-${row.id}'),
                  onPressed: () => _removeRow(row),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: '行を削除',
                ),
        ),
      ],
    );
  }
}
