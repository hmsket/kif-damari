import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/app_popup_menu_style.dart';

enum _MoreMenuSection { sort, delete }

/// ホーム画面ヘッダーの ⋮ メニュー。
///
/// 並び替え・削除は、その場で子項目を字下げして展開するアコーディオン形式。
class HomeHeaderMoreMenu extends StatefulWidget {
  final bool showEditInHeader;
  final bool showSortInHeader;
  final bool showDeleteInHeader;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onSortTabs;
  final VoidCallback onSortKifs;
  final VoidCallback onDeleteTabs;
  final VoidCallback onDeleteKifs;

  const HomeHeaderMoreMenu({
    super.key,
    required this.showEditInHeader,
    required this.showSortInHeader,
    required this.showDeleteInHeader,
    required this.enabled,
    required this.onEdit,
    required this.onSortTabs,
    required this.onSortKifs,
    required this.onDeleteTabs,
    required this.onDeleteKifs,
  });

  @override
  State<HomeHeaderMoreMenu> createState() => _HomeHeaderMoreMenuState();
}

class _HomeHeaderMoreMenuState extends State<HomeHeaderMoreMenu> {
  _MoreMenuSection? _expandedSection;

  void _toggleSection(_MoreMenuSection section) {
    setState(() {
      _expandedSection = _expandedSection == section ? null : section;
    });
  }

  Widget _childItem(String label, VoidCallback onPressed) {
    return MenuItemButton(
      style: AppPopupMenuStyle.itemStyle,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.only(left: 40),
        child: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showEditItem = !widget.showEditInHeader;
    final showSortItem = !widget.showSortInHeader;
    final showDeleteItem = !widget.showDeleteInHeader;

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
            onPressed: widget.enabled ? widget.onEdit : null,
            child: const Text('編集'),
          ),
        if (showSortItem) ...[
          MenuItemButton(
            style: AppPopupMenuStyle.itemStyle,
            leadingIcon: const Icon(Icons.swap_vert_outlined, size: 20),
            closeOnActivate: false,
            onPressed: widget.enabled
                ? () => _toggleSection(_MoreMenuSection.sort)
                : null,
            child: const Text('並び替え'),
          ),
          if (_expandedSection == _MoreMenuSection.sort) ...[
            _childItem('タブを並び替え', widget.onSortTabs),
            _childItem('棋譜を並び替え', widget.onSortKifs),
          ],
        ],
        if (showDeleteItem) ...[
          MenuItemButton(
            style: AppPopupMenuStyle.itemStyle,
            leadingIcon: const Icon(Icons.delete_outlined, size: 20),
            closeOnActivate: false,
            onPressed: widget.enabled
                ? () => _toggleSection(_MoreMenuSection.delete)
                : null,
            child: const Text('削除'),
          ),
          if (_expandedSection == _MoreMenuSection.delete) ...[
            _childItem('タブを削除する', widget.onDeleteTabs),
            _childItem('棋譜を削除する', widget.onDeleteKifs),
          ],
        ],
      ],
    );
  }
}
