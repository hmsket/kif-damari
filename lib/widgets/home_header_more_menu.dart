import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/app_popup_menu_style.dart';

/// ホーム画面ヘッダーの ⋮ メニュー。
class HomeHeaderMoreMenu extends StatelessWidget {
  final bool showEditInHeader;
  final bool showSortInHeader;
  final bool showDeleteInHeader;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onSortKifs;
  final VoidCallback onDelete;

  const HomeHeaderMoreMenu({
    super.key,
    required this.showEditInHeader,
    required this.showSortInHeader,
    required this.showDeleteInHeader,
    required this.enabled,
    required this.onEdit,
    required this.onSortKifs,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final showEditItem = !showEditInHeader;
    final showSortItem = !showSortInHeader;
    final showDeleteItem = !showDeleteInHeader;

    if (!showEditItem && !showSortItem && !showDeleteItem) {
      return const SizedBox.shrink();
    }

    return MenuAnchor(
      style: AppPopupMenuStyle.menuStyle,
      builder: (BuildContext context, MenuController controller, Widget? child) {
        return IconButton(
          icon: const Icon(Icons.more_vert),
          tooltip: 'メニュー',
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
        );
      },
      menuChildren: [
        if (showEditItem)
          MenuItemButton(
            style: AppPopupMenuStyle.itemStyle,
            leadingIcon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: enabled ? onEdit : null,
            child: const Text('編集'),
          ),
        if (showSortItem)
          MenuItemButton(
            style: AppPopupMenuStyle.itemStyle,
            leadingIcon: const Icon(Icons.swap_vert_outlined, size: 20),
            onPressed: enabled ? onSortKifs : null,
            child: const Text('並び替え'),
          ),
        if (showDeleteItem)
          MenuItemButton(
            style: AppPopupMenuStyle.itemStyle,
            leadingIcon: const Icon(Icons.delete_outlined, size: 20),
            onPressed: enabled ? onDelete : null,
            child: const Text('削除'),
          ),
      ],
    );
  }
}
