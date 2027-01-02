import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/tab_name_dialog.dart';

void showAddTabDialog(BuildContext context, VoidCallback onRefresh) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => AddTabDialogContent(onRefresh: onRefresh),
  );
}

class AddTabDialogContent extends StatelessWidget {
  final VoidCallback onRefresh;

  const AddTabDialogContent({
    super.key,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return TabNameDialog(
      title: 'タブを追加',
      confirmLabel: '追加',
      successMessage: 'タブを追加しました',
      onSuccess: onRefresh,
      onSubmit: (name) async {
        final count = await TabDao().countTabByName(name);
        if (count > 0) {
          return 'すでに同じタブ名があります';
        }

        final maxOrder = await TabDao().getMaxTabOrder();
        await TabDao().insertTab(TabEntity(
          title: name,
          tabOrder: maxOrder + 1,
        ));
        return null;
      },
    );
  }
}
