import 'package:flutter/material.dart';

/// 未保存の変更がある場合の確認ダイアログで選ばれた操作。
enum DiscardChangesAction {
  /// ダイアログを閉じて編集を続ける。
  continueEditing,

  /// 変更を破棄して閉じる。
  discard,

  /// 保存して閉じる。
  save,
}

/// 未保存の変更がある場合の確認ダイアログ。
/// 選択された操作を返す。ダイアログ外操作で閉じられた場合は編集続行として扱う。
Future<DiscardChangesAction> showDiscardChangesDialog(
  BuildContext context,
) async {
  final result = await showDialog<DiscardChangesAction>(
    context: context,
    barrierDismissible: false, // ダイアログ外タップで閉じないように統一
    builder: (context) => const DiscardChangesDialogContent(),
  );
  return result ?? DiscardChangesAction.continueEditing;
}

class DiscardChangesDialogContent extends StatelessWidget {
  const DiscardChangesDialogContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28.0), // ダイアログ全体の角丸(28px)に統一
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // タイトル
            const Text(
              '未保存の変更があります',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // 警告アイコン
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFFF9500),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 説明文
            const Text(
              '保存せずに閉じると、変更は破棄されます',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),

            // 縦並びボタンエリア（カプセル型ボタン）
            SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 編集続行ボタン (カプセル型)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      DiscardChangesAction.continueEditing,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: const BorderSide(color: Color(0xFFCCCCCC), width: 1.5),
                      shape: const StadiumBorder(), // 完全な丸み（カプセル型）
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      'まだ編集する',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 破棄ボタン (カプセル型)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      DiscardChangesAction.discard,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD32F2F),
                      side: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
                      shape: const StadiumBorder(), // 完全な丸み（カプセル型）
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      '破棄して閉じる',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 保存ボタン (カプセル型)
                  ElevatedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      DiscardChangesAction.save,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF222222),
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(), // 完全な丸み（カプセル型）
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      '保存して閉じる',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
