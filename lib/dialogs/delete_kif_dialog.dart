import 'package:flutter/material.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';
import 'package:kifdamari/widgets/dialog_action_buttons.dart';

void showDeleteSelectedKifsDialog(BuildContext context, int count, Future<void> Function() onDeleteConfirmed) {
  showDialog(
    context: context,
    barrierDismissible: false, // ダイアログ外タップで閉じないように統一
    builder: (context) => DeleteSelectedKifsDialogContent(
      count: count,
      onDeleteConfirmed: onDeleteConfirmed,
    ),
  );
}

class DeleteSelectedKifsDialogContent extends StatelessWidget {
  final int count;
  final Future<void> Function() onDeleteConfirmed;

  const DeleteSelectedKifsDialogContent({
    super.key,
    required this.count,
    required this.onDeleteConfirmed,
  });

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
              '棋譜を削除します',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // 赤いゴミ箱アイコン
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFFF2D46),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(
                  Icons.delete,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 説明文
            Text(
              '選択した棋譜：$count 件',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),

            DialogActionButtons(
              onCancel: () => Navigator.pop(context),
              onConfirm: () async {
                await onDeleteConfirmed();
                if (context.mounted) {
                  Navigator.pop(context);
                  ShowSuccessSnackbar.show(
                      context, "$count件の棋譜を削除しました");
                }
              },
              confirmLabel: '削除',
            ),
          ],
        ),
      ),
    );
  }
}
