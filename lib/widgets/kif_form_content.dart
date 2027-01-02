import 'package:flutter/material.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/constants.dart';
import 'package:kifdamari/widgets/kif_colors.dart';

class KifFormContent extends StatefulWidget {
  final KifEntity? initialKif;
  final String confirmButtonText;
  final String? errorMessage;
  final Function(String? error) onErrorMessageChanged;
  final Future<void> Function({
    required String title,
    required String detail,
    required String? kifPath,
    required int color,
  }) onSubmit;

  const KifFormContent({
    super.key,
    this.initialKif,
    required this.confirmButtonText,
    required this.errorMessage,
    required this.onErrorMessageChanged,
    required this.onSubmit,
  });

  @override
  State<KifFormContent> createState() => _KifFormContentState();
}

class _KifFormContentState extends State<KifFormContent> {
  late final TextEditingController _titleController;
  late final TextEditingController _detailController;

  late int _selectedColor;
  String? _kfilePath;

  static const List<Map<String, dynamic>> _colorData = KifColors.palette;

  /// ダイアログ内のスウォッチ表示だけ少し濃く見せる色。
  ///
  /// 保存する色（カードに反映される色）は KifColors.palette の値のまま使う。
  static const Map<int, Color> _swatchColors = {
    0xFFFFFFFF: Color(0xFFFFFFFF),
    0xFFF7D6D3: Color(0xFFEF9A9A),
    0xFFFFE6C7: Color(0xFFFFCC80),
    0xFFFFF6CC: Color(0xFFFFE082),
    0xFFE6F5D6: Color(0xFFA5D6A7),
    0xFFDFF5EE: Color(0xFF80DEEA),
    0xFFE3F1F8: Color(0xFF90CAF9),
    0xFFE9DDF8: Color(0xFFCE93D8),
  };

  static const BorderRadius _fieldBorderRadius = BorderRadius.all(
    Radius.circular(10),
  );
  static const Color _fieldBorderColor = Color(0xFFCCCCCC);
  static const Color _fieldLabelColor = Color(0xFF888888);

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialKif?.title ?? '');
    _detailController = TextEditingController(text: widget.initialKif?.detail ?? '');

    final initialColor = widget.initialKif?.color ?? KifColors.resolveDefaultColor(AppSettings());
    final colorExists = _colorData.any((c) => c['value'] == initialColor);
    _selectedColor = colorExists ? initialColor : colorWhite;

    _kfilePath = widget.initialKif?.kifPath;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    bool alignLabelWithHint = false,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _fieldLabelColor, fontSize: 13),
      floatingLabelStyle: const TextStyle(
        color: _fieldLabelColor,
        fontSize: 13,
      ),
      alignLabelWithHint: alignLabelWithHint,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: _fieldBorderRadius,
        borderSide: const BorderSide(color: _fieldBorderColor, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: _fieldBorderRadius,
        borderSide: const BorderSide(color: Color(0xFF222222), width: 1.5),
      ),
    );
  }

  Widget _buildColorSwatch(Map<String, dynamic> data) {
    final int colorVal = data['value'] as int;
    final String label = data['label'] as String;
    final Color color = _swatchColors[colorVal] ?? Color(colorVal);
    final bool selected = colorVal == _selectedColor;
    final Color accent = Color.lerp(color, Colors.black, 0.35)!;

    return GestureDetector(
      key: ValueKey('kif_color_$label'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedColor = colorVal),
      child: Container(
        width: 28,
        height: 28,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? accent : const Color(0xFFD2D2D7),
            width: selected ? 2 : 1,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? Icon(Icons.check, size: 16, color: accent)
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28.0),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initialKif == null ? '棋譜を追加' : '棋譜を編集',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _titleController,
                        style: const TextStyle(fontSize: 16, color: Colors.black87),
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(label: 'タイトル'),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _detailController,
                        style: const TextStyle(fontSize: 16, color: Colors.black87),
                        minLines: 3,
                        maxLines: 4,
                        textAlignVertical: TextAlignVertical.top,
                        decoration: _fieldDecoration(
                          label: '詳細',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '色',
                        style: TextStyle(
                          fontSize: 13,
                          color: _fieldLabelColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: _colorData.map(_buildColorSwatch).toList(),
                      ),
                      if (widget.errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          widget.errorMessage!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.black87,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'キャンセル',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      widget.onSubmit(
                        title: _titleController.text,
                        detail: _detailController.text,
                        kifPath: _kfilePath,
                        color: _selectedColor,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF222222),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      widget.confirmButtonText,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
