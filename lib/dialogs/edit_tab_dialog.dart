import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/tab_name_dialog.dart';

void showEditTabDialog(BuildContext context, TabEntity tab, VoidCallback onRefresh) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => EditTabDialogContent(tab: tab, onRefresh: onRefresh),
  );
}

class EditTabDialogContent extends StatelessWidget {
  final TabEntity tab;
  final VoidCallback onRefresh;

  const EditTabDialogContent({
    super.key,
    required this.tab,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return TabNameDialog(
      title: 'タブ名を編集',
      initialText: tab.title,
      confirmLabel: '更新',
      successMessage: 'タブ名を更新しました',
      onSuccess: onRefresh,
      onSubmit: (name) async {
        // 変更がない場合は重複チェックを行わずにそのまま保存する。
        if (name != tab.title) {
          final count = await TabDao().countTabByName(name);
          if (count > 0) {
            return 'すでに同じタブ名があります';
          }
        }

        final updatedTab = TabEntity(
          id: tab.id,
          title: name,
          tabOrder: tab.tabOrder,
        );
        await TabDao().updateTab(updatedTab);
        return null;
      },
    );
  }
}
