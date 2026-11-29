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
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28.0),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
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
  final ScrollController _scrollController = ScrollController();
  int _nextRowId = 0;
  List<String> _duplicateKeys = const [];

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
    _scrollController.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      _rows.add(_newRow());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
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

  List<String> _findDuplicateKeys() {
    final counts = <String, int>{};
    final order = <String>[];
    for (final row in _rows) {
      final key = row.keyController.text.trim();
      if (key.isEmpty) continue;
      if (!counts.containsKey(key)) {
        order.add(key);
      }
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return [
      for (final key in order)
        if (counts[key]! > 1) key,
    ];
  }

  void _save() {
    final duplicates = _findDuplicateKeys();
    if (duplicates.isNotEmpty) {
      setState(() {
        _duplicateKeys = duplicates;
      });
      return;
    }
    Navigator.of(context).pop(_collectInfo());
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '対局情報を編集する',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 0, 44, 8),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    '項目名',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF888888),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Text(
                    '値',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF888888),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              controller: _scrollController,
              padding: EdgeInsets.zero,
              itemCount: _rows.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final row = _rows[index];
                return _buildRow(row);
              },
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('game-info-add'),
              onPressed: _addRow,
              icon: const Icon(Icons.add, size: 18),
              label: const Text(
                '行を追加',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF666666),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
            ),
          ),
          if (_duplicateKeys.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              key: const ValueKey('game-info-error'),
              '項目名が重複しています: ${_duplicateKeys.join('、')}',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFFD32F2F),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                key: const ValueKey('game-info-cancel'),
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: const BorderSide(color: Color(0xFFCCCCCC), width: 1.5),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                child: const Text(
                  'キャンセル',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                key: const ValueKey('game-info-save'),
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF222222),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
                child: const Text(
                  '保存',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(_GameInfoRow row) {
    final decoration = InputDecoration(
      isDense: true,
      filled: true,
      fillColor:
          row.isHandicap ? const Color(0xFFF0F0F0) : const Color(0xFFFAFAFA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC), width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF222222), width: 1.5),
      ),
    );

    final textStyle = TextStyle(
      fontSize: 14,
      color: row.isHandicap ? const Color(0xFF888888) : Colors.black87,
    );

    final keyField = TextField(
      key: ValueKey('game-info-key-${row.id}'),
      controller: row.keyController,
      readOnly: row.isHandicap,
      style: textStyle,
      decoration: decoration,
    );

    final valueField = TextField(
      key: ValueKey('game-info-value-${row.id}'),
      controller: row.valueController,
      readOnly: row.isHandicap,
      style: textStyle,
      decoration: decoration,
    );

    return Row(
      children: [
        Expanded(flex: 2, child: keyField),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: valueField),
        SizedBox(
          width: 44,
          child: row.isHandicap
              ? const Icon(
                  Icons.lock_outline,
                  size: 20,
                  color: Color(0xFF888888),
                )
              : IconButton(
                  key: ValueKey('game-info-delete-${row.id}'),
                  onPressed: () => _removeRow(row),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: const Color(0xFF888888),
                  tooltip: '行を削除',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    alignment: Alignment.centerRight,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
        ),
      ],
    );
  }
}
