import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';

void showSortTabsDialog(BuildContext context, List<TabEntity> currentTabs, VoidCallback onRefresh) {
  showDialog(
    context: context,
    builder: (context) => SortTabsDialogContent(currentTabs: currentTabs, onRefresh: onRefresh),
  );
}

class SortTabsDialogContent extends StatefulWidget {
  final List<TabEntity> currentTabs;
  final VoidCallback onRefresh;

  const SortTabsDialogContent({
    super.key,
    required this.currentTabs,
    required this.onRefresh,
  });

  @override
  State<SortTabsDialogContent> createState() => _SortTabsDialogContentState();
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

const double _listTileHorizontalPadding = 12.0;
const double _handleIconPadding = 8.0;
const double _handleIconSize = 24.0;

/// ハンドルのタップ領域の左端からアイテム右端までの幅。
///
/// この範囲全体をドラッグ開始領域にして、アイコンの際や行の上下で
/// 反応が抜けないようにする。
const double _handleDragRegionWidth = _handleIconPadding * 2 +
    _handleIconSize +
    _listTileHorizontalPadding;

class _SortTabsDialogContentState extends State<SortTabsDialogContent> {
  late List<TabEntity> tempTabs;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    tempTabs = List.from(widget.currentTabs);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              // タイトル
              const Text(
                'タブの並び替え',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // 並び替えリスト
              SizedBox(
                height: 380,
                child: Container(
                  key: const ValueKey('sort_tabs_list_frame'),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: _listBorderSide,
                    ),
                  ),
                  // スクロール中だけ細いバーを出し、止まると消す。
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: false,
                    thickness: 4.0,
                    radius: const Radius.circular(2.0),
                    child: ReorderableListView.builder(
                      scrollController: _scrollController,
                      padding: EdgeInsets.zero,
                      itemCount: tempTabs.length,
                      buildDefaultDragHandles: false, // デフォルトの長押し挙動を無効化
                      proxyDecorator: (child, index, animation) {
                        return Material(
                          type: MaterialType.transparency,
                          child: child,
                        );
                      },
                      itemBuilder: (context, index) {
                        final tab = tempTabs[index];
                        return Container(
                          key: ValueKey(tab.id),
                          color: index.isEven ? _rowColorEven : _rowColorOdd,
                          child: Stack(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: _listTileHorizontalPadding,
                                ),
                                title: Text(
                                  tab.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                                trailing: const Padding(
                                  padding: EdgeInsets.all(_handleIconPadding),
                                  child: Icon(
                                    Icons.drag_handle,
                                    color: Colors.grey,
                                    size: _handleIconSize,
                                  ),
                                ),
                              ),
                              // ハンドルのタップ領域の左端からアイテム右端まで、
                              // 全高をドラッグ開始領域にする。
                              Positioned(
                                top: 0,
                                bottom: 0,
                                right: 0,
                                width: _handleDragRegionWidth,
                                child: _SortHandleDragStartListener(
                                  index: index,
                                  child: const ColoredBox(
                                    color: Colors.transparent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      onReorder: (oldIndex, newIndex) {
                        setState(() {
                          if (oldIndex < newIndex) {
                            newIndex -= 1;
                          }
                          final item = tempTabs.removeAt(oldIndex);
                          tempTabs.insert(newIndex, item);
                        });
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 右寄せ横並びのボタンエリア（カプセル型ボタン）
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // キャンセルボタン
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

                  // 更新ボタン
                  ElevatedButton(
                    onPressed: () => _updateTabOrders(context),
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
                      '更新',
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

  Future<void> _updateTabOrders(BuildContext context) async {
    await TabDao().updateAllTabOrders(tempTabs);
    if (!context.mounted) return;
    ShowSuccessSnackbar.show(context, "タブの並び順を更新しました");
    Navigator.pop(context);

    widget.onRefresh();
  }
}

/// ハンドル領域のドラッグを、リストのスクロールより先に確定させる開始リスナー。
///
/// [ReorderableDragStartListener] は移動量がタッチスロップを超えてからでないと
/// ドラッグを確定しないため、同じ領域を覆うリストのスクロール判定と競合する。
/// 遅延ゼロの [DelayedMultiDragGestureRecognizer] を使うと、ポインタダウン直後に
/// ドラッグが確定するので、ハンドルからは並び替えだけが始まる。
class _SortHandleDragStartListener extends ReorderableDragStartListener {
  const _SortHandleDragStartListener({
    required super.child,
    required super.index,
    super.key,
    super.enabled,
  });

  @override
  MultiDragGestureRecognizer createRecognizer() {
    return DelayedMultiDragGestureRecognizer(
      debugOwner: this,
      delay: Duration.zero,
    );
  }
}
