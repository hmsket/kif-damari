import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';
import 'package:kifdamari/widgets/dialog_action_buttons.dart';

void showDeleteTabDialog(BuildContext context, TabEntity tab, VoidCallback onRefresh) {
  showDialog(
    context: context,
    barrierDismissible: false, // ダイアログ外タップで閉じないように統一
    builder: (context) => DeleteTabDialogContent(tab: tab, onRefresh: onRefresh),
  );
}

class DeleteTabDialogContent extends StatelessWidget {
  final TabEntity tab;
  final VoidCallback onRefresh;

  const DeleteTabDialogContent({
    super.key,
    required this.tab,
    required this.onRefresh,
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
              'タブを削除します',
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

            // 説明文（対象のタブ名）
            Text(
              '選択したタブ：${tab.title}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),

            // 補足注意書き（タブ内棋譜の一括削除）
            const Text(
              'タブ内の棋譜もすべて削除されます',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),

            DialogActionButtons(
              onCancel: () => Navigator.pop(context),
              onConfirm: () => _deleteTab(context),
              confirmLabel: '削除',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTab(BuildContext context) async {
    await TabDao().deleteTab(tab.id!);
    if (context.mounted) {
      Navigator.pop(context);
      ShowSuccessSnackbar.show(context, "タブを削除しました");
      onRefresh();
    }
  }
}
