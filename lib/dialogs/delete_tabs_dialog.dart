import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';

void showDeleteTabsDialog(
  BuildContext context,
  List<TabEntity> tabs,
  VoidCallback onRefresh, {
  TabDao? tabDao,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => DeleteTabsDialogContent(
      tabs: tabs,
      onRefresh: onRefresh,
      tabDao: tabDao,
    ),
  );
}

class DeleteTabsDialogContent extends StatefulWidget {
  final List<TabEntity> tabs;
  final VoidCallback onRefresh;
  final TabDao? tabDao;

  const DeleteTabsDialogContent({
    super.key,
    required this.tabs,
    required this.onRefresh,
    this.tabDao,
  });

  @override
  State<DeleteTabsDialogContent> createState() =>
      _DeleteTabsDialogContentState();
}

const Color _rowColorEven = Color(0xFFFAFAFA);
const Color _rowColorOdd = Color(0xFFF0F0F0);

/// 「棋譜を編集」ダイアログの入力欄に合わせた枠線。
///
/// リストの始まりだけを示すため、上にのみ線を引く。
const Color _listBorderColor = Color(0xFFCCCCCC);
const double _listBorderWidth = 1.5;
const BorderSide _listBorderSide =
    BorderSide(color: _listBorderColor, width: _listBorderWidth);

class _DeleteTabsDialogContentState extends State<DeleteTabsDialogContent> {
  final Set<int> _selectedTabIds = {};
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleTab(TabEntity tab) {
    final id = tab.id;
    if (id == null) return;
    setState(() {
      if (!_selectedTabIds.remove(id)) {
        _selectedTabIds.add(id);
      }
    });
  }

  Future<void> _proceedToConfirm() async {
    final selectedTabs = widget.tabs
        .where((tab) => _selectedTabIds.contains(tab.id))
        .toList();
    if (selectedTabs.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => DeleteTabsConfirmDialog(tabs: selectedTabs),
    );
    if (confirmed != true || !mounted) return;

    final dao = widget.tabDao ?? TabDao();
    await dao.deleteTabs(
      selectedTabs.map((tab) => tab.id!).toList(),
    );
    if (!mounted) return;
    ShowSuccessSnackbar.show(context, 'タブを削除しました');
    Navigator.pop(context);
    widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.5;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28.0),
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'タブを削除',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: Container(
                  key: const ValueKey('delete_tabs_list_frame'),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: _listBorderSide,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        // スクロール中だけ細いバーを出し、止まると消す。
                        child: Scrollbar(
                          controller: _scrollController,
                          thumbVisibility: false,
                          thickness: 4.0,
                          radius: const Radius.circular(2.0),
                          child: ListView.builder(
                            controller: _scrollController,
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            itemCount: widget.tabs.length,
                            itemBuilder: (context, index) {
                              final tab = widget.tabs[index];
                              final selected =
                                  _selectedTabIds.contains(tab.id);
                              return Container(
                                key: ValueKey('delete_tab_row_${tab.id}'),
                                color:
                                    index.isEven ? _rowColorEven : _rowColorOdd,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    key: ValueKey('delete_tab_tile_${tab.id}'),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    leading: Checkbox(
                                      key: ValueKey(
                                          'delete_tab_checkbox_${tab.id}'),
                                      value: selected,
                                      onChanged: (_) => _toggleTab(tab),
                                    ),
                                    title: Text(
                                      tab.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    onTap: () => _toggleTab(tab),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: const BorderSide(
                        color: Color(0xFFCCCCCC),
                        width: 1.5,
                      ),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      'キャンセル',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed:
                        _selectedTabIds.isEmpty ? null : _proceedToConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF222222),
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      '確認',
                      style: TextStyle(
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

class DeleteTabsConfirmDialog extends StatelessWidget {
  final List<TabEntity> tabs;

  const DeleteTabsConfirmDialog({
    super.key,
    required this.tabs,
  });

  @override
  Widget build(BuildContext context) {
    final tabNames = tabs.map((tab) => tab.title).join('、');

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28.0),
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
            Text(
              '選択したタブ：$tabNames',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              '選択したタブと、中の棋譜がすべて削除されます',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black87,
                    side: const BorderSide(
                      color: Color(0xFFCCCCCC),
                      width: 1.5,
                    ),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    'キャンセル',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF222222),
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    '削除',
                    style: TextStyle(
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
    );
  }
}
