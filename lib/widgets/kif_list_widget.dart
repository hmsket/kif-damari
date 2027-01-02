import 'package:flutter/material.dart';
import 'package:reorderable_grid/reorderable_grid.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/dialogs/delete_kif_dialog.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/kif_tile_style.dart';
import 'kif_list_item.dart';

class KifListWidget extends StatefulWidget {
  final int tabId;
  final AppMode mode;
  final VoidCallback onRefresh;
  final ValueChanged<Set<int>>? onSelectionChanged;

  /// 削除モードに入る前に選ばれていた棋譜 ID。
  ///
  /// タブをまだ開いていない状態で「タブ内全選択」された場合にも、
  /// タブを開いたときに選択状態を引き継ぐために使う。
  final Set<int> initiallySelectedKifIds;

  final VoidCallback? onAddKifPressed; // ★ コールバックを追加

  /// テストから差し替えられる棋譜 DAO。
  final KifDao? kifDao;

  /// 並び替えモードでカードのドラッグが始まったときに、
  /// ドラッグ元のタブ ID とともに呼ばれる。
  final void Function(int tabId)? onSortDragStart;

  /// ドラッグ中にポインタが移動したときに、グローバル座標で呼ばれる。
  final void Function(Offset globalPosition)? onSortDragUpdate;

  /// ドラッグ終了時に呼ばれる。ドロップ位置（キャンセル時は null）が渡る。
  ///
  /// 戻り値が true の場合、この一覧側の並び替え処理は行わない
  /// （タブをまたぐ移動として親が処理する）。
  final bool Function(KifEntity kif, Offset? globalPosition)? onSortDragEnd;

  const KifListWidget({
    super.key,
    required this.tabId,
    required this.mode,
    required this.onRefresh,
    this.onSelectionChanged,
    this.initiallySelectedKifIds = const <int>{},
    this.onAddKifPressed, // ★ コールバックを追加
    this.kifDao,
    this.onSortDragStart,
    this.onSortDragUpdate,
    this.onSortDragEnd,
  });

  @override
  State<KifListWidget> createState() => KifListWidgetState();
}

class KifListWidgetState extends State<KifListWidget>
    with AutomaticKeepAliveClientMixin {
  Future<List<KifEntity>>? _kifuFuture;
  List<KifEntity>? _tempKifs;
  Future<List<KifEntity>>? _appliedFuture;

  int _lastKifCount = 0;
  bool _isFirstLoadDone = false;

  final Set<int> _selectedKifIds = {};

  KifEntity? _draggingKif;
  bool _suppressNextReorder = false;

  /// ドラッグ開始時に掴んだ位置（カード左上からの相対座標）と
  /// ドラッグ中カードのサイズ。タブをまたぐドラッグでも、同一タブ内の
  /// Reorderable 標準と同じ「カードの実体」を基準に挿入位置を決めるために使う。
  Offset? _dragPointerOffset;
  Size? _dragItemSize;
  Offset? _pointerDownPosition;

  /// 詳細リストの並び替えドラッグ中、カードの表示位置をポインタの
  /// 横移動に追随させるためのオフセット。
  ///
  /// ReorderableListView は縦方向の移動だけをドラッグ位置に反映するため、
  /// そのままではタブ切り替えで横にスライドしてもカードが元の横位置に
  /// 残ってしまう。ポインタの横移動分を浮遊表示側で補う。
  final ValueNotifier<Offset> _sortDragVisualOffset =
      ValueNotifier<Offset>(Offset.zero);

  /// 別タブからドラッグされてきたカードを、この一覧の何番目に
  /// 挿入するかを示す。null のときは外部からの挿入表示なし。
  int? _externalInsertionIndex;
  double _sortListItemExtent = 0;

  int? get externalInsertionIndex => _externalInsertionIndex;

  double get _sortListGapExtent =>
      _sortListItemExtent > 0 ? _sortListItemExtent : 80.0;

  final GlobalKey _sortGridKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  double _savedScrollOffset = 0.0;
  double _savedScrollProgress = 0.0;
  bool _restoreByProgress = false;
  bool _restorePending = false;
  bool _restoreScheduled = false;
  bool? _lastIsGridView;

  @override
  bool get wantKeepAlive => true;

  KifDao get _kifDao => widget.kifDao ?? KifDao();

  int get selectedCount => _selectedKifIds.length;

  Set<int> get selectedKifIds => Set.unmodifiable(_selectedKifIds);

  /// この一覧の選択状態をすべて解除する。
  void clearSelection() {
    if (_selectedKifIds.isEmpty) return;
    setState(() {
      _selectedKifIds.clear();
    });
    _notifySelectionChanged();
  }

  /// この一覧の棋譜がすべて選択されているか。
  bool get areAllKifsSelected =>
      _tempKifs != null &&
      _tempKifs!.isNotEmpty &&
      _selectedKifIds.length >= _tempKifs!.length;

  /// この一覧の棋譜が1件でも選択されているか。
  bool get hasSelectedKifs => _selectedKifIds.isNotEmpty;

  /// タブ内の棋譜を全選択する。全選択中なら全解除する。
  void toggleSelectAll() {
    final kifs = _tempKifs;
    if (kifs == null || kifs.isEmpty) return;
    setState(() {
      if (areAllKifsSelected) {
        _selectedKifIds.clear();
      } else {
        _selectedKifIds
          ..clear()
          ..addAll(kifs.map((kif) => kif.id).whereType<int>());
      }
    });
    _notifySelectionChanged();
  }

  bool get isKifEmpty {
    if (_tempKifs != null) return _tempKifs!.isEmpty;
    if (!_isFirstLoadDone) return true;
    return _lastKifCount == 0;
  }

  int get kifCount => _tempKifs?.length ?? _lastKifCount;

  @override
  void initState() {
    super.initState();
    if (widget.mode == AppMode.delete) {
      _selectedKifIds.addAll(widget.initiallySelectedKifIds);
    }
    _scrollController.addListener(_saveScrollPosition);
    _loadKifu();
  }

  void _notifySelectionChanged() {
    widget.onSelectionChanged?.call(Set.unmodifiable(_selectedKifIds));
  }

  @override
  void dispose() {
    _scrollController.removeListener(_saveScrollPosition);
    _scrollController.dispose();
    _sortDragVisualOffset.dispose();
    super.dispose();
  }

  /// 現在のスクロール位置をピクセル値と全体に対する比率で覚える。
  void _saveScrollPosition() {
    final positions = _scrollController.positions;
    if (positions.isEmpty) return;
    final position = positions.first;
    // レイアウト前の値で、覚えている位置を上書きしない。
    if (!position.hasViewportDimension || !position.hasContentDimensions) {
      return;
    }
    _savedScrollOffset = position.pixels;
    final maxScrollExtent = position.maxScrollExtent;
    _savedScrollProgress = maxScrollExtent > 0
        ? (position.pixels / maxScrollExtent).clamp(0.0, 1.0)
        : 0.0;
  }

  void _scheduleScrollRestore() {
    if (_restoreScheduled) return;
    _restoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restoreScheduled = false;
      _restoreScrollPosition();
    });
  }

  /// 再読み込み後に、覚えた位置を新しい maxScrollExtent にクランプして復元する。
  void _restoreScrollPosition() {
    if (!_restorePending || !mounted) return;
    final positions = _scrollController.positions;
    if (positions.isEmpty) return;

    final position = positions.first;
    // レイアウトが完了していない間は復元しない（保存位置を壊さない）。
    if (!position.hasViewportDimension || !position.hasContentDimensions) {
      return;
    }
    final maxScrollExtent = position.maxScrollExtent;
    final target = (_restoreByProgress
            ? _savedScrollProgress * maxScrollExtent
            : _savedScrollOffset)
        .clamp(0.0, maxScrollExtent)
        .toDouble();
    _restorePending = false;
    _restoreByProgress = false;
    if ((position.pixels - target).abs() > 1) {
      _scrollController.jumpTo(target);
    }
  }

  @override
  void didUpdateWidget(KifListWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode && widget.mode != AppMode.delete) {
      _selectedKifIds.clear();
    }
    // 並び替えモードの出入りでは再読み込みをしない。
    // 表示中の一覧をそのまま使い続けることで、モード切替直後に長押しした
    // ドラッグのジェスチャ認識が一覧の差し替えで失われるのを防ぎ、
    // 保存（確定）時に一覧が再構築されて点滅するのも防ぐ。
    final bool enteringSort =
        oldWidget.mode != widget.mode && widget.mode == AppMode.sort;
    final bool leavingSort =
        oldWidget.mode == AppMode.sort && widget.mode != AppMode.sort;
    if (oldWidget.tabId != widget.tabId ||
        (oldWidget.mode != widget.mode && !enteringSort && !leavingSort)) {
      _loadKifu();
    }
  }

  void refreshFromParent() {
    _loadKifu();
  }

  void _loadKifu() {
    _saveScrollPosition();
    _restorePending = true;
    setState(() {
      // 再読み込み中も直前に表示していた一覧を保持する（点滅防止）。
      // 初回読み込み時のみ _tempKifs が null のためスピナーを表示する。
      // 挿入用の隙間はここでは消さない。新しい一覧を反映するフレームで
      // シフトを即座にゼロへ戻す（ドロップ時のちらつき防止）。
      _kifuFuture = _kifDao.getKifsByTab(widget.tabId);
    });
  }

  /// 表示中の並び順を DB に保存する。
  ///
  /// 保存は永続化だけを行い、一覧の再読み込みはしない。表示中の内容と
  /// スクロール位置をそのまま保つことで、確定時の点滅を防ぐ。
  Future<void> saveOrder() async {
    await persistOrder();
  }

  /// 表示中の並び順だけを DB に保存する（再読み込みはしない）。
  Future<void> persistOrder() async {
    if (_tempKifs != null) {
      await _kifDao.updateAllKifOrders(_tempKifs!);
    }
  }

  void _handleSortDragStart(List<KifEntity> kifs, int index) {
    if (index < 0 || index >= kifs.length) return;
    _suppressNextReorder = false;
    final kif = kifs[index];
    _draggingKif = kif;
    _sortDragVisualOffset.value = Offset.zero;

    // ドラッグ中カードの実体（サイズと掴んだ位置）を覚えておく。
    // タブをまたいだ後も、この矩形を基準に同一タブ内と同じ挿入判定を行う。
    Offset? pointerOffset;
    Size? itemSize;
    final key = _shiftKey(kif.id!);
    final renderBox = _collectItemRenderBoxes({key})[key];
    if (renderBox != null) {
      final rect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
      final grab = _pointerDownPosition == null
          ? rect.size.center(Offset.zero)
          : _pointerDownPosition! - rect.topLeft;
      pointerOffset = Offset(
        grab.dx.clamp(0.0, rect.width).toDouble(),
        grab.dy.clamp(0.0, rect.height).toDouble(),
      );
      itemSize = rect.size;
    }
    _dragPointerOffset = pointerOffset;
    _dragItemSize = itemSize;

    widget.onSortDragStart?.call(widget.tabId);
  }

  void _handleSortPointerDown(PointerDownEvent event) {
    _pointerDownPosition = event.position;
  }

  void _handleSortPointerMove(PointerMoveEvent event) {
    if (_draggingKif == null) return;
    final downPosition = _pointerDownPosition;
    if (downPosition != null) {
      _sortDragVisualOffset.value =
          Offset(event.position.dx - downPosition.dx, 0);
    }
    widget.onSortDragUpdate?.call(event.position);
  }

  void _handleSortPointerUp(PointerUpEvent event) {
    _finishSortDrag(event.position);
  }

  void _handleSortPointerCancel(PointerCancelEvent event) {
    _finishSortDrag(null);
  }

  void _finishSortDrag(Offset? globalPosition) {
    final kif = _draggingKif;
    if (kif == null) return;
    _draggingKif = null;
    _sortDragVisualOffset.value = Offset.zero;

    final suppressInternalReorder =
        widget.onSortDragEnd?.call(kif, globalPosition) ?? false;
    _dragPointerOffset = null;
    _dragItemSize = null;
    if (suppressInternalReorder) {
      // 別タブへの移動として親が処理するため、内部の並び替えは走らせない。
      _suppressNextReorder = true;
    }
  }

  /// ドラッグ中カードの現在の矩形を返す。ドラッグ開始前は null。
  ///
  /// ポインタ位置だけではなくカードの実体位置で挿入判定するために使う。
  Rect? dragRectAt(Offset globalPosition) {
    final size = _dragItemSize;
    final grab = _dragPointerOffset;
    if (size == null || grab == null) return null;
    return (globalPosition - grab) & size;
  }

  /// 別タブで進行中のドラッグ位置を受け取り、この一覧での挿入位置を
  /// 更新する。タブ切り替え後もカードがずれて隙間が空くフィードバックを
  /// 出すために使う。
  void updateExternalInsertion(Offset globalPosition, {Rect? draggedRect}) {
    final index = insertionIndexAtGlobal(
      globalPosition,
      draggedRect: draggedRect,
    );
    if (index == _externalInsertionIndex) return;
    setState(() {
      _externalInsertionIndex = index;
    });
  }

  /// 別タブからのドラッグに対する挿入表示を消す。
  void clearExternalInsertion() {
    if (_externalInsertionIndex == null) return;
    setState(() {
      _externalInsertionIndex = null;
    });
  }

  /// グローバル座標 [globalPosition] にドロップしたときに、この一覧の
  /// 何番目の位置へ挿入するかを返す。
  ///
  /// [draggedRect] が渡された場合は、ポインタ位置ではなくドラッグ中カードの
  /// 実体の中心を基準にする。同一タブ内の Reorderable 系はカードの実体同士の
  /// 重なりで挿入位置を決めているため、カードが既存棋譜と同じ位置にあるときは
  /// 既存棋譜を優先（挿入位置は既存棋譜の後ろ）する。
  ///
  /// 一覧がまだ読み込まれていない場合は null（移動先の末尾へ追加）を返す。
  int? insertionIndexAtGlobal(Offset globalPosition, {Rect? draggedRect}) {
    final kifs = _tempKifs;
    if (kifs == null) return null;
    if (kifs.isEmpty) return 0;

    final reference = draggedRect?.center ?? globalPosition;
    final isGrid = _isGridView;
    final keys = kifs.map((kif) => _shiftKey(kif.id!)).toSet();
    final renderBoxes = _collectItemRenderBoxes(keys);
    if (renderBoxes.isEmpty) return kifs.length;

    if (!isGrid) {
      // 外部ドラッグ用の隙間の高さを、実際のリスト項目に合わせる。
      for (final kif in kifs) {
        final renderBox = renderBoxes[_shiftKey(kif.id!)];
        if (renderBox != null) {
          _sortListItemExtent = renderBox.size.height;
          break;
        }
      }
    }

    int count = 0;
    for (final kif in kifs) {
      final renderBox = renderBoxes[_shiftKey(kif.id!)];
      if (renderBox == null) continue;
      final rect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
      if (isGrid) {
        if (reference.dy > rect.bottom) {
          count++;
        } else if (reference.dy >= rect.top &&
            reference.dx >= rect.center.dx) {
          count++;
        }
      } else if (reference.dy >= rect.center.dy) {
        count++;
      }
    }
    return count;
  }

  Key _shiftKey(int kifId) => ValueKey(
      _isGridView ? 'sort_grid_shift_$kifId' : 'sort_shift_$kifId');

  Offset _gridShiftExtent(int index) {
    final renderObject = _sortGridKey.currentContext?.findRenderObject();
    final double width = renderObject is RenderBox &&
            renderObject.hasSize
        ? renderObject.size.width
        : MediaQuery.sizeOf(context).width;
    final double contentWidth =
        width - KifTileStyle.gridPadding.horizontal;
    if (contentWidth <= 0) return Offset.zero;

    final crossAxisCount =
        KifTileStyle.gridCrossAxisCount(context, contentWidth);
    final cellWidth =
        KifTileStyle.gridTileWidth(crossAxisCount, contentWidth);
    final cellHeight = cellWidth + KifGridItem.textAreaHeight;
    final crossAxisStride =
        cellWidth + KifTileStyle.gridCrossAxisSpacing;
    final mainAxisStride =
        cellHeight + KifTileStyle.gridMainAxisSpacing;

    if (index % crossAxisCount < crossAxisCount - 1) {
      return Offset(crossAxisStride, 0);
    }
    return Offset(
      -crossAxisStride * (crossAxisCount - 1),
      mainAxisStride,
    );
  }

  Map<Key, RenderBox> _collectItemRenderBoxes(Set<Key> keys) {
    final result = <Key, RenderBox>{};
    void visit(Element element) {
      final key = element.widget.key;
      if (key != null && keys.contains(key) && !result.containsKey(key)) {
        final renderObject = element.renderObject;
        if (renderObject is RenderBox &&
            renderObject.attached &&
            renderObject.hasSize) {
          result[key] = renderObject;
        }
      }
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    return result;
  }

  Future<void> deleteSelectedKifs() async {
    if (_selectedKifIds.isEmpty) return;
    showDeleteSelectedKifsDialog(context, _selectedKifIds.length, () async {
      await _kifDao.deleteKifs(_selectedKifIds.toList());
      _selectedKifIds.clear();
      _notifySelectionChanged();
      _loadKifu();
      widget.onRefresh();
    });
  }

  /// ホームの表示形式がグリッドかどうか（設定「homeViewMode」、デフォルトはグリッド）
  bool get _isGridView {
    final viewMode = AppSettings().get<String>('homeViewMode');
    return viewMode != 'list';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 設定変更（表示形式の切替）にも追随できるよう ValueListenableBuilder で包む
    return ValueListenableBuilder(
      valueListenable: AppSettings().listenable,
      builder: (context, _, __) {
        final isGrid = _isGridView;
        if (_lastIsGridView != null && _lastIsGridView != isGrid) {
          _saveScrollPosition();
          _restoreByProgress = true;
          _restorePending = true;
        }
        _lastIsGridView = isGrid;
        return FutureBuilder<List<KifEntity>>(
          future: _kifuFuture,
          builder: (context, snapshot) {
          bool snapSortShift = false;
          // 新しい Future の結果が届いたら、保持している一覧を差し替える。
          // 同じ Future の再ビルドでは差し替えない（並べ替え中の _tempKifs を尊重する）。
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData &&
              !identical(_kifuFuture, _appliedFuture)) {
            _tempKifs = snapshot.data;
            _appliedFuture = _kifuFuture;
            // ドロップ確定後の実データ反映と同時に挿入用の隙間を消し、
            // カードのシフトをアニメーションさせず即座にゼロへ戻す。
            // 隙間を先に閉じてから一覧を差し替えると、シフトの補間と
            // レイアウト変更が重なってカードが一瞬散らばって見える。
            if (_externalInsertionIndex != null) {
              _externalInsertionIndex = null;
              snapSortShift = true;
            }
          }

          // スピナーは一度も一覧を表示していない初回読み込み時のみ。
          if (_tempKifs == null &&
              snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final kifs = _tempKifs ?? snapshot.data ?? [];

          final bool countChanged = _lastKifCount != kifs.length;
          final bool shouldNotify = !_isFirstLoadDone || (countChanged && kifs.isEmpty);

          _lastKifCount = kifs.length;
          _isFirstLoadDone = true;

          if (shouldNotify && widget.mode == AppMode.normal) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                widget.onRefresh();
              }
            });
          }
          // 棋譜が空のときの表示。
          // 並び替えモードでは空になっても並び替え用のウィジェットを
          // 作り直さない（_buildSortList / _buildSortGrid 側で表示する）。
          if (kifs.isEmpty &&
              widget.mode != AppMode.sort &&
              widget.mode != AppMode.delete) {
            return _buildEmptyKifState();
          }
          // スクロール可能なウィジェットを組み立てた後のフレームで位置を復元する。
          // 新しい一覧が反映される前（前の一覧を表示中）には復元しない。
          if (_restorePending && identical(_kifuFuture, _appliedFuture)) {
            _scheduleScrollRestore();
          }
          if (widget.mode == AppMode.sort) {
            return _isGridView
                ? _buildSortGrid(kifs, snapSortShift: snapSortShift)
                : _buildSortList(kifs, snapSortShift: snapSortShift);
          }

          final Widget list = _isGridView ? _buildGrid(kifs) : _buildList(kifs);
          if (widget.mode != AppMode.delete) return list;
          return Column(
            children: [
              _buildDeleteSelectAllBar(kifs),
              Expanded(child: list),
            ],
          );
        },
        );
      },
    );
  }

  /// 削除モードの一覧上部に表示する「すべて選択 (N件)」バー。
  Widget _buildDeleteSelectAllBar(List<KifEntity> kifs) {
    final bool allSelected =
        kifs.isNotEmpty && _selectedKifIds.length >= kifs.length;
    final bool noneSelected = _selectedKifIds.isEmpty;
    final bool? value = allSelected ? true : noneSelected ? false : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              key: ValueKey('delete_select_all_checkbox_${widget.tabId}'),
              tristate: true,
              value: value,
              onChanged: kifs.isEmpty ? null : (_) => toggleSelectAll(),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: kifs.isEmpty ? null : toggleSelectAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'すべて選択 (${kifs.length}件)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: KifTileStyle.primaryText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 棋譜が1件もないときの「棋譜を追加する」表示。
  ///
  /// 編集・並び替え・削除モードでは追加操作を行わないため、
  /// 通常モードのときだけボタンを表示する。
  Widget _buildEmptyKifState() {
    if (widget.mode != AppMode.normal) {
      return const SizedBox.shrink();
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 40.0),
        child: OutlinedButton.icon(
          onPressed: widget.onAddKifPressed,
          icon: const Icon(Icons.add, size: 20), // ＋アイコン
          label: const Text(
            '棋譜を追加する',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: KifTileStyle.background,
            foregroundColor: KifTileStyle.selectedTabBackground,
            side: BorderSide.none,
            elevation: 0,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
          ),
        ),
      ),
    );
  }

  /// 並べ替えモード（詳細リスト表示）: カードの長押しドラッグで並べ替え
  Widget _buildSortList(
    List<KifEntity> kifs, {
    bool snapSortShift = false,
  }) {
    // 並び替え用のウィジェットは、一覧が空になっても作り直さず同じ位置に
    // 置き続ける。ドロップ直後に元タブが空になると、ドラッグの終了処理が
    // 走る前にウィジェットが破棄され、浮遊表示（Overlay）が残ることがある。
    final gapIndex = _externalInsertionIndex;
    return Listener(
      onPointerDown: _handleSortPointerDown,
      onPointerMove: _handleSortPointerMove,
      onPointerUp: _handleSortPointerUp,
      onPointerCancel: _handleSortPointerCancel,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ReorderableListView.builder(
            scrollController: _scrollController,
            itemCount: kifs.length,
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) {
              return ValueListenableBuilder<Offset>(
                valueListenable: _sortDragVisualOffset,
                builder: (context, visualOffset, _) {
                  return Transform.translate(
                    offset: visualOffset,
                    child: Material(
                      key: const ValueKey('sort_drag_proxy'),
                      elevation: 80,
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: child,
                    ),
                  );
                },
              );
            },
            onReorderStart: (index) => _handleSortDragStart(kifs, index),
            onReorder: (oldIndex, newIndex) {
              if (_suppressNextReorder) {
                _suppressNextReorder = false;
                return;
              }
              // 外部からの挿入表示中は、この一覧自身の並び替えは走らない。
              if (gapIndex != null) return;
              setState(() {
                if (oldIndex < newIndex) newIndex -= 1;
                final item = kifs.removeAt(oldIndex);
                kifs.insert(newIndex, item);
                _tempKifs = List.from(kifs);
              });
            },
            itemBuilder: (context, index) {
              final kif = kifs[index];
              final shift = gapIndex != null && index >= gapIndex
                  ? Offset(0, _sortListGapExtent)
                  : Offset.zero;
              // カード全体を長押しドラッグの開始領域にする（ハンドルは表示しない）
              return _AnimatedReorderShift(
                key: _shiftKey(kif.id!),
                shift: shift,
                snap: snapSortShift,
                child: ReorderableDelayedDragStartListener(
                  key: ValueKey('sort_${kif.id}'),
                  index: index,
                  child: KifListItem(
                    kif: kif,
                    mode: widget.mode,
                    onRefresh: _loadKifu,
                    index: index,
                  ),
                ),
              );
            },
          ),
          if (kifs.isEmpty) _buildEmptyKifState(),
        ],
      ),
    );
  }

  /// 詳細リスト表示（通常・編集・削除モード）
  Widget _buildList(List<KifEntity> kifs) {
    return ListView.builder(
      controller: _scrollController,
      itemCount: kifs.length,
      itemBuilder: (context, index) {
        final kif = kifs[index];
        final isSelected = _selectedKifIds.contains(kif.id);

        return KifListItem(
          key: ValueKey('list_${kif.id}'),
          kif: kif,
          mode: widget.mode,
          onRefresh: _loadKifu,
          isSelected: isSelected,
          onChanged: widget.mode == AppMode.delete
              ? (selected) {
                  setState(() {
                    if (selected == true) {
                      _selectedKifIds.add(kif.id!);
                    } else {
                      _selectedKifIds.remove(kif.id!);
                    }
                  });
                  _notifySelectionChanged();
                }
              : null,
        );
      },
    );
  }

  /// グリッド表示（通常・編集・削除モード）: 盤タイルを並べる
  Widget _buildGrid(List<KifEntity> kifs) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double contentWidth =
            constraints.maxWidth - KifTileStyle.gridPadding.horizontal;
        return GridView.builder(
          controller: _scrollController,
          padding: KifTileStyle.gridPadding,
          gridDelegate: KifTileStyle.gridDelegate(
            context,
            contentWidth,
            textAreaHeight: KifGridItem.textAreaHeight,
          ),
          itemCount: kifs.length,
          itemBuilder: (context, index) {
            final kif = kifs[index];
            final isSelected = _selectedKifIds.contains(kif.id);

            return KifGridItem(
              key: ValueKey('grid_${kif.id}'),
              kif: kif,
              mode: widget.mode,
              onRefresh: _loadKifu,
              isSelected: isSelected,
              onChanged: widget.mode == AppMode.delete
                  ? (selected) {
                      setState(() {
                        if (selected == true) {
                          _selectedKifIds.add(kif.id!);
                        } else {
                          _selectedKifIds.remove(kif.id!);
                        }
                      });
                      _notifySelectionChanged();
                    }
                  : null,
            );
          },
        );
      },
    );
  }

  /// 並べ替えモード（グリッド表示）: 盤タイルの長押しドラッグで並べ替え
  Widget _buildSortGrid(
    List<KifEntity> kifs, {
    bool snapSortShift = false,
  }) {
    // 並び替え用のウィジェットは、一覧が空になっても作り直さず同じ位置に
    // 置き続ける。ドロップ直後に元タブが空になると、ドラッグの終了処理が
    // 走る前にウィジェットが破棄され、浮遊表示（Overlay）が残ることがある。
    final gapIndex = _externalInsertionIndex;
    return Listener(
      onPointerDown: _handleSortPointerDown,
      onPointerMove: _handleSortPointerMove,
      onPointerUp: _handleSortPointerUp,
      onPointerCancel: _handleSortPointerCancel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double contentWidth =
              constraints.maxWidth - KifTileStyle.gridPadding.horizontal;
          return Stack(
            fit: StackFit.expand,
            children: [
              ReorderableGridView.builder(
                key: _sortGridKey,
                controller: _scrollController,
                padding: KifTileStyle.gridPadding,
                gridDelegate: KifTileStyle.gridDelegate(
                  context,
                  contentWidth,
                  textAreaHeight: KifGridItem.textAreaHeight,
                ),
                itemCount: kifs.length,
                proxyDecorator: (child, index, animation) {
                  // 掴んだタイルだけ少し拡大し、影で浮かせる。
                  return Transform.scale(
                    scale: 1.05,
                    child: Material(
                      key: const ValueKey('sort_grid_drag_proxy'),
                      elevation: 8,
                      shadowColor: Colors.black45,
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: child,
                    ),
                  );
                },
                onReorderStart: (index) => _handleSortDragStart(kifs, index),
                onReorder: (oldIndex, newIndex) {
                  if (_suppressNextReorder) {
                    _suppressNextReorder = false;
                    return;
                  }
                  // 外部からの挿入表示中は、この一覧自身の並び替えは走らない。
                  if (gapIndex != null) return;
                  setState(() {
                    final item = kifs.removeAt(oldIndex);
                    kifs.insert(newIndex, item);
                    _tempKifs = List.from(kifs);
                  });
                },
                itemBuilder: (context, index) {
                  final kif = kifs[index];
                  final shift = gapIndex != null && index >= gapIndex
                      ? _gridShiftExtent(index)
                      : Offset.zero;
                  return _AnimatedReorderShift(
                    key: _shiftKey(kif.id!),
                    shift: shift,
                    snap: snapSortShift,
                    child: KifGridItem(
                      key: ValueKey('sort_grid_${kif.id}'),
                      kif: kif,
                      mode: widget.mode,
                      onRefresh: _loadKifu,
                    ),
                  );
                },
              ),
              if (kifs.isEmpty) _buildEmptyKifState(),
            ],
          );
        },
      ),
    );
  }
}

class _AnimatedReorderShift extends StatefulWidget {
  const _AnimatedReorderShift({
    super.key,
    required this.shift,
    required this.child,
    this.snap = false,
  });

  final Offset shift;
  final Widget child;

  /// true のとき、今回のシフト変更をアニメーションせず即座に反映する。
  ///
  /// ドロップ確定で実データを反映するフレームでは、隙間のシフトと
  /// 一覧のレイアウト変更が同時に起きる。補間を挟むとカードが本来の
  /// 位置からずれて「散らばる」ように見えるため、そのフレームだけ
  /// アニメーションを止めて最終位置へ合わせる。
  final bool snap;

  @override
  State<_AnimatedReorderShift> createState() => _AnimatedReorderShiftState();
}

class _AnimatedReorderShiftState extends State<_AnimatedReorderShift>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 250);

  late final AnimationController _controller;
  late Offset _startOffset;
  late Offset _targetOffset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    _startOffset = widget.shift;
    _targetOffset = widget.shift;
  }

  Offset get _currentOffset {
    if (!_controller.isAnimating) return _targetOffset;
    final double t = Curves.easeInOut.transform(_controller.value);
    return Offset.lerp(_startOffset, _targetOffset, t)!;
  }

  @override
  void didUpdateWidget(covariant _AnimatedReorderShift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.snap) {
      // 実行中の補間を打ち切り、最終位置へ即座に合わせる。
      _controller.stop();
      _startOffset = widget.shift;
      _targetOffset = widget.shift;
      return;
    }
    if (widget.shift == _targetOffset) return;
    _startOffset = _currentOffset;
    _targetOffset = widget.shift;
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          Transform.translate(offset: _currentOffset, child: child),
      child: widget.child,
    );
  }
}
