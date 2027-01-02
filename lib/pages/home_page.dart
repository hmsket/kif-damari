import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/logic/backup_service.dart';
import 'package:kifdamari/logic/incoming_kif_service.dart';
import 'package:kifdamari/logic/kif_import_service.dart';
import 'package:kifdamari/logic/pending_kif_sender.dart';
import 'package:kifdamari/logic/thumbnail_manager.dart';
import 'package:kifdamari/pages/kif_editor_page.dart';
import 'package:kifdamari/pages/kif_viewer_page.dart';
import 'package:kifdamari/settings/kif_reward_setting.dart';
import 'package:kifdamari/snackbars/show_error_snackbar.dart';
import 'package:kifdamari/widgets/app_popup_menu_style.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/constants.dart';
import 'package:kifdamari/widgets/delete_selection_badge.dart';
import 'package:kifdamari/widgets/home_drawer.dart';
import 'package:kifdamari/widgets/home_header_more_menu.dart';
import 'package:kifdamari/widgets/kif_colors.dart';
import 'package:kifdamari/widgets/mode_badge.dart';
import 'package:kifdamari/widgets/sort_guide_badge.dart';
import 'package:kifdamari/database/dao/tab_dao.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:kifdamari/dialogs/add_tab_dialog.dart';
import 'package:kifdamari/dialogs/delete_kif_dialog.dart';
import 'package:kifdamari/dialogs/delete_tabs_dialog.dart';
import 'package:kifdamari/dialogs/edit_tab_dialog.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';
import 'package:kifdamari/widgets/kif_list_widget.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';
import 'package:kifdamari/widgets/kif_tile_style.dart';
import 'package:kifdamari/widgets/sort_tab_slide_view.dart';

enum AppMode { normal, edit, sort, delete }

class HomePage extends StatefulWidget {
  /// テストから差し替えられるタブ DAO。
  final TabDao? tabDao;

  /// テストから差し替えられる棋譜 DAO。
  final KifDao? kifDao;

  /// テストでフォント取得を避けるためのフラグ。
  final bool useGoogleFonts;

  const HomePage({
    super.key,
    this.tabDao,
    this.kifDao,
    this.useGoogleFonts = true,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  TabDao get _tabDao => widget.tabDao ?? TabDao();
  KifDao get _kifDao => widget.kifDao ?? KifDao();

  late Future<List<TabEntity>> _tabsFuture;
  late final AppSettings _settings;
  late final ValueListenable<dynamic> _settingsListenable;
  AppMode _currentMode = AppMode.normal;
  TabController? _tabController; 
  int _currentTabIndex = 0;

  final Map<int, GlobalKey<KifListWidgetState>> _listKeys = {};
  final List<GlobalKey> _tabSlotKeys = [];
  final GlobalKey _editTabBarLayerKey = GlobalKey();
  final ValueNotifier<int> _editTabPillRepaint = ValueNotifier<int>(0);
  final Map<int, Set<int>> _selectedKifIdsByTab = {};
  final Map<int, int> _tabKifCounts = {};
  final GlobalKey _listAreaKey = GlobalKey();

  static const double _edgeZoneWidth = 56.0;
  static const Duration _edgeInitialDelay = Duration(milliseconds: 500);
  static const Duration _edgeRepeatInterval = Duration(milliseconds: 700);

  bool _isSortDragging = false;
  bool _sortTabSwitched = false;
  int _edgeDirection = 0;
  Timer? _edgeSwitchTimer;

  /// ドラッグ元のタブ ID（端ゾーンで切り替えた後も保持する）。
  int? _sortSourceTabId;

  /// 現在表示しているタブ ID（外部ドラッグの挿入表示先の判定に使う）。
  int? _activeTabId;

  final List<String> _incomingKifUris = [];
  bool _isProcessingIncomingKif = false;

  bool _isSearching = false;
  String _searchQuery = '';
  List<KifEntity>? _searchKifs;
  Map<int, String> _searchTabTitles = const {};
  int _searchRequestId = 0;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _rootStackKey = GlobalKey();
  final GlobalKey _searchIconKey = GlobalKey();
  late final AnimationController _searchAnimationController;
  Rect? _searchAnimationSource;
  Rect? _searchAnimationTarget;
  bool _isClosingSearch = false;
  static const Duration _searchAnimationDuration =
      Duration(milliseconds: 220);
  static const Curve _searchRevealCurve = _SearchRevealCurve();
  static const double _searchPrefixCenterX = 20.0;

  @override
  void initState() {
    super.initState();
    _settings = AppSettings();
    _searchAnimationController = AnimationController(
      vsync: this,
      duration: _searchAnimationDuration,
    )..addStatusListener(_onSearchAnimationStatusChanged);
    _tabReorderController = AnimationController(
      vsync: this,
      duration: _tabReorderAnimationDuration,
    )..addStatusListener((_) {
        if (mounted) setState(() {});
      });
    _settingsListenable = _settings.listenable;
    _settingsListenable.addListener(_onSettingsChanged);
    _loadTabs();
    _migrateThumbnails();
    _sendPendingKifs();
    IncomingKifService.listen(_enqueueIncomingKifUri);
    BackupService.restoreRevision.addListener(_onRestoreCompleted);
  }

  /// 既存のサムネイルを現在の文字サイズ仕様にそろえる。
  Future<void> _migrateThumbnails() async {
    try {
      final count = await ThumbnailManager.migrateExistingThumbnails(
        kifDao: _kifDao,
        settings: _settings,
      );
      if (count > 0 && mounted) _refresh();
    } catch (e) {
      debugPrint('既存サムネイルの移行をスキップしました: $e');
    }
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    setState(() {});
  }

  /// バックアップからの復元でDBが置き換わった際に、画面を丸ごと読み直す。
  void _onRestoreCompleted() {
    if (!mounted) return;
    final oldController = _tabController;
    _tabController = null;
    _listKeys.clear();
    _isSortDragging = false;
    _sortTabSwitched = false;
    _sortSourceTabId = null;
    _activeTabId = null;
    _cancelEdgeTimer();
    setState(() {
      _currentTabIndex = 0;
      _loadTabs();
    });
    _migrateThumbnails();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldController?.dispose();
    });
  }

  void _enqueueIncomingKifUri(String uri) {
    _incomingKifUris.add(uri);
    _processIncomingKifUris();
  }

  Future<void> _processIncomingKifUris() async {
    if (_isProcessingIncomingKif) return;
    _isProcessingIncomingKif = true;
    try {
      while (_incomingKifUris.isNotEmpty) {
        final uri = _incomingKifUris.removeAt(0);
        await _openIncomingKif(uri);
      }
    } finally {
      _isProcessingIncomingKif = false;
    }
  }

  /// 他のアプリから受け取った棋譜を現在のタブへ登録し、再生画面で開く。
  Future<void> _openIncomingKif(String uri) async {
    try {
      final tabs = await _tabDao.getAllTabs();
      if (tabs.isEmpty) {
        if (mounted) ShowErrorSnackbar.show(context, '棋譜を登録するタブがありません');
        return;
      }

      final currentIndex = _tabController?.index ?? _currentTabIndex;
      final tabIndex =
          currentIndex >= 0 && currentIndex < tabs.length ? currentIndex : 0;

      final kif = await const KifImportService().importFromUri(
        uri: uri,
        tabId: tabs[tabIndex].id!,
      );

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => KifViewerPage(kifEntity: kif),
        ),
      );
      if (mounted) _refresh();
    } catch (e) {
      debugPrint('受信した棋譜ファイルの読み込みエラー: $e');
      if (mounted) ShowErrorSnackbar.show(context, '棋譜ファイルを開けませんでした');
    }
  }

  /// アプリ起動時に、オフラインで退避した「送信待ち」棋譜の自動送信を試みる。
  Future<void> _sendPendingKifs() async {
    try {
      final int sentCount = await PendingKifSender.instance.sendPendingKifs();
      if (sentCount > 0 && mounted) {
        _refresh();
      }
    } catch (e) {
      debugPrint('送信待ち棋譜の自動送信に失敗しました: $e');
    }
  }

  void _loadTabs() {
    _tabsOverride = null;
    _tabsFuture = _tabDao.getAllTabs();
  }

  void _startSearch() {
    if (_isSearching) return;
    _syncTabIndex();
    _searchController.clear();
    final rootBox = _rootStackKey.currentContext?.findRenderObject();
    final Rect sourceRect;
    final Rect targetRect;
    if (rootBox is RenderBox && rootBox.hasSize && rootBox.attached) {
      sourceRect = _measureSearchIconRect(rootBox);
      targetRect = _computeSearchTargetRect(rootBox);
    } else {
      sourceRect = const Rect.fromLTWH(0, 0, 24, 24);
      targetRect = const Rect.fromLTWH(56, 4, 328, 48);
    }
    final requestId = ++_searchRequestId;
    setState(() {
      _isSearching = true;
      _isClosingSearch = false;
      _searchAnimationSource = sourceRect;
      _searchAnimationTarget = targetRect;
      _searchQuery = '';
      _searchKifs = null;
      _searchTabTitles = const {};
    });
    _searchAnimationController.forward(from: 0);
    // アニメーション完了を待たず、入力欄が生成された直後のフレームで
    // すぐにフォーカスを当てる。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isSearching && !_isClosingSearch) {
        _searchFocusNode.requestFocus();
      }
    });
    _loadSearchData(requestId);
  }

  Rect _measureSearchIconRect(RenderBox rootBox) {
    final rootOrigin = rootBox.localToGlobal(Offset.zero);
    final iconBox = _searchIconKey.currentContext?.findRenderObject();
    if (iconBox is RenderBox && iconBox.hasSize && iconBox.attached) {
      final topLeft = iconBox.localToGlobal(Offset.zero) - rootOrigin;
      return topLeft & iconBox.size;
    }
    final top = MediaQuery.paddingOf(context).top;
    return Rect.fromCenter(
      center: Offset(rootBox.size.width - 96, top + kToolbarHeight / 2),
      width: 24,
      height: 24,
    );
  }

  Rect _computeSearchTargetRect(RenderBox rootBox) {
    final padding = MediaQuery.paddingOf(context);
    const fieldHeight = 48.0;
    // 左側に戻るボタン（AppBar leading 56px）を置く分だけ右から始める。
    const backButtonWidth = 56.0;
    final left = padding.left + backButtonWidth;
    final right = math.max(left + 1.0, rootBox.size.width - padding.right - 16.0);
    final top =
        padding.top + (kToolbarHeight - fieldHeight) / 2;
    return Rect.fromLTRB(left, top, right, top + fieldHeight);
  }

  void _clearSearchQuery() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
    });
    _searchFocusNode.requestFocus();
  }

  void _onSearchAnimationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _isClosingSearch) {
      _completeCloseSearch();
    }
  }

  Future<void> _loadSearchData(int requestId) async {
    try {
      final tabs = await _tabDao.getAllTabs();
      List<KifEntity> kifs;
      try {
        kifs = await _kifDao.getAllKifs();
      } catch (_) {
        // タブごとの取得しか提供しない DAO でも検索できるようにする。
        kifs = [];
        for (final tab in tabs) {
          final tabId = tab.id;
          if (tabId == null) continue;
          kifs.addAll(await _kifDao.getKifsByTab(tabId));
        }
      }
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchTabTitles = {
          for (final tab in tabs)
            if (tab.id != null) tab.id!: tab.title,
        };
        _searchKifs = kifs;
      });
    } catch (e) {
      debugPrint('棋譜検索の読み込みエラー: $e');
    }
  }

  void _closeSearch() {
    if (!_isSearching || _isClosingSearch) return;
    _searchFocusNode.unfocus();
    ++_searchRequestId;
    _isClosingSearch = true;
    if (_searchAnimationController.isDismissed ||
        _searchAnimationController.value <= 0) {
      _completeCloseSearch();
      return;
    }
    _searchAnimationController.reverse();
  }

  void _completeCloseSearch() {
    if (!mounted) return;
    _searchController.clear();
    setState(() {
      _isSearching = false;
      _isClosingSearch = false;
      _searchQuery = '';
      _searchKifs = null;
      _searchTabTitles = const {};
      _searchAnimationSource = null;
      _searchAnimationTarget = null;
    });
  }

  /// 全角英数字・全角スペースを半角にそろえ、大文字小文字を無視して比較する。
  String _normalizeForSearch(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else if (rune == 0x3000) {
        buffer.writeCharCode(0x20);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().toLowerCase();
  }

  List<KifEntity> _filteredSearchKifs() {
    final kifs = _searchKifs;
    if (kifs == null) return const [];
    final query = _normalizeForSearch(_searchQuery).trim();
    if (query.isEmpty) return const [];
    return kifs.where((kif) {
      final title = _normalizeForSearch(kif.title);
      final detail = _normalizeForSearch(kif.detail ?? '');
      final tabTitle =
          _normalizeForSearch(_searchTabTitles[kif.tabId] ?? '');
      final pending = kif.isPendingSend ? _normalizeForSearch('送信待ち') : '';
      return title.contains(query) ||
          detail.contains(query) ||
          tabTitle.contains(query) ||
          pending.contains(query);
    }).toList();
  }

  Future<void> _openSearchResult(KifEntity kif) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KifViewerPage(kifEntity: kif),
      ),
    );
    if (!mounted) return;
    _refresh();
    if (_isSearching) {
      _loadSearchData(_searchRequestId);
    }
  }

  Widget _buildSearchResults() {
    final results = _filteredSearchKifs();
    if (results.isEmpty) {
      return const SizedBox.expand();
    }
    final isGrid = _settings.get<String>('homeViewMode') != 'list';
    if (isGrid) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final double contentWidth =
              constraints.maxWidth - KifTileStyle.gridPadding.horizontal;
          return GridView.builder(
            padding: KifTileStyle.gridPadding,
            gridDelegate: KifTileStyle.gridDelegate(
              context,
              contentWidth,
              textAreaHeight: KifGridItem.textAreaHeight,
            ),
            itemCount: results.length,
            itemBuilder: (context, index) {
              final kif = results[index];
              return KifGridItem(
                key: ValueKey('search_${kif.id}'),
                kif: kif,
                mode: AppMode.normal,
                onRefresh: _refresh,
                onTap: () => _openSearchResult(kif),
              );
            },
          );
        },
      );
    }
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final kif = results[index];
        return KifListItem(
          key: ValueKey('search_${kif.id}'),
          kif: kif,
          mode: AppMode.normal,
          onRefresh: _refresh,
          onTap: () => _openSearchResult(kif),
        );
      },
    );
  }

  Widget _buildSearchField() {
    // タブ名・棋譜カードと同じ Noto Sans JP にそろえる。
    final String? fontFamily =
        widget.useGoogleFonts ? GoogleFonts.notoSansJp().fontFamily : null;
    return Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        autofocus: true,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontFamily: fontFamily),
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: '棋譜を検索',
          hintStyle: TextStyle(
            color: KifTileStyle.secondaryText,
            fontFamily: fontFamily,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: KifTileStyle.fill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          prefixIcon: SizedBox(width: 20, height: 20),
          prefixIconConstraints: BoxConstraints(minWidth: 32, minHeight: 32),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: '検索文字をクリア',
                  onPressed: _clearSearchQuery,
                ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 40, minHeight: 40),
        ),
      ),
    );
  }

  Widget _buildSearchBarOverlay() {
    final source = _searchAnimationSource;
    final target = _searchAnimationTarget;
    if (source == null || target == null) return const SizedBox.shrink();
    final prefixCenter = target.topLeft +
        const Offset(_searchPrefixCenterX, 24.0);
    final field = Stack(
      children: [
        Positioned.fromRect(
          rect: target,
          child: _buildSearchField(),
        ),
      ],
    );
    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: target,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                if (!_isClosingSearch) _searchFocusNode.requestFocus();
              },
              child: const SizedBox.expand(),
            ),
          ),
          AnimatedBuilder(
            animation: _searchAnimationController,
            child: field,
            builder: (context, child) {
              final progress =
                  _searchRevealCurve.transform(_searchAnimationController.value);
              final clipRect = Rect.lerp(source, target, progress)!;
              final iconCenter = Offset.lerp(
                source.center,
                prefixCenter,
                progress,
              )!;
              final iconSize = 20.0 + 4.0 * (1.0 - progress);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: _SearchRevealClip(
                      rect: clipRect,
                      child: child,
                    ),
                  ),
                  Positioned(
                    left: iconCenter.dx - iconSize / 2,
                    top: iconCenter.dy - iconSize / 2,
                    width: iconSize,
                    height: iconSize,
                    child: IgnorePointer(
                      child: Icon(Icons.search, size: iconSize),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _syncTabIndex() {
    if (_tabController != null) {
      _currentTabIndex = _tabController!.index;
    }
  }

  void _updateMode(AppMode mode) {
    _syncTabIndex();
    if (_currentMode == AppMode.delete && mode != AppMode.delete) {
      for (final ids in _selectedKifIdsByTab.values) {
        ids.clear();
      }
    }
    setState(() {
      _currentMode = mode;
    });
    // モードに入るとタブにチェックボックスやアイコンが付いて横幅が
    // 広がり、選択中のタブが見切れることがある。モード遷移後に
    // 選択中タブが完全に見える位置までタブバーを移動させる。
    if (mode != AppMode.normal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _ensureSelectedTabVisible();
      });
    }
  }

  /// 並び替えモードでタブを長押しドラッグしたときの状態。
  List<TabEntity>? _tabDragTabs;
  List<TabEntity>? _tabDragInitialTabs;

  /// ドラッグ中のリアルタイム並び替えを即座に画面へ反映するための上書き。
  List<TabEntity>? _tabsOverride;

  static const Duration _tabReorderAnimationDuration =
      Duration(milliseconds: 180);
  static const Curve _tabReorderCurve = Curves.easeOutCubic;
  late final AnimationController _tabReorderController;
  Map<int, double> _tabReorderStartOffsets = {};

  /// ドラッグ中タブを追従表示するオーバーレイ。
  final ValueNotifier<Offset> _tabDragPosition =
      ValueNotifier<Offset>(Offset.zero);
  OverlayEntry? _tabDragOverlayEntry;
  Offset _tabDragGrabOffset = Offset.zero;
  double _tabDragFixedTop = 0;
  int? _draggingTabId;

  static const double _tabChipHeight = 36.0;
  static const double _tabChipRadius = 18.0;

  Rect? _tabSlotRectAt(int index) {
    if (index < 0 || index >= _tabSlotKeys.length) return null;
    final renderObject =
        _tabSlotKeys[index].currentContext?.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  void _handleTabSortDragStart(
    BuildContext context,
    List<TabEntity> tabs,
    int index,
    LongPressStartDetails details,
  ) {
    if (_currentMode != AppMode.sort || index < 0 || index >= tabs.length) {
      return;
    }
    final tab = tabs[index];
    final tabId = tab.id;
    if (tabId == null) return;

    _draggingTabId = tabId;
    _tabDragTabs = List<TabEntity>.from(tabs);
    _tabDragInitialTabs = List<TabEntity>.from(tabs);

    final Rect tabContentRect = _tabSlotRectAt(index) ??
        Rect.fromCenter(
          center: details.globalPosition,
          width: 80,
          height: 24,
        );

    final Rect tabChipRect = Rect.fromLTWH(
      tabContentRect.left,
      tabContentRect.center.dy - _tabChipHeight / 2,
      tabContentRect.width,
      _tabChipHeight,
    );
    _tabDragGrabOffset = details.globalPosition - tabChipRect.topLeft;
    _tabDragFixedTop = tabChipRect.top;
    _tabDragPosition.value = tabChipRect.topLeft;

    final isSelected = tabId == _activeTabId;
    _tabDragOverlayEntry?.remove();
    _tabDragOverlayEntry = OverlayEntry(
      builder: (overlayContext) => _buildTabDragOverlay(
        tab,
        tabChipRect.width,
        isSelected,
      ),
    );
    Overlay.of(context).insert(_tabDragOverlayEntry!);
    setState(() {});
  }

  void _handleTabSortDragUpdate(LongPressMoveUpdateDetails details) {
    if (_draggingTabId == null) return;
    // 追随は横方向のみ。縦位置はタブバー内の元の位置に固定する。
    _tabDragPosition.value = Offset(
      details.globalPosition.dx - _tabDragGrabOffset.dx,
      _tabDragFixedTop,
    );
    _updateTabOrderDuringDrag(details.globalPosition.dx);
  }

  void _handleTabSortDragEnd(LongPressEndDetails details) {
    if (_draggingTabId == null) {
      _clearTabDragState();
      return;
    }
    _updateTabOrderDuringDrag(details.globalPosition.dx);
    final finalTabs = _tabDragTabs;
    final initialTabs = _tabDragInitialTabs;
    _clearTabDragState();
    if (finalTabs == null || initialTabs == null) return;
    if (!_sameTabOrder(finalTabs, initialTabs)) {
      _persistTabOrder(finalTabs);
    }
  }

  void _handleTabSortDragCancel() {
    final initialTabs = _tabDragInitialTabs;
    final currentTabs = _tabDragTabs;
    _clearTabDragState();
    if (initialTabs != null &&
        currentTabs != null &&
        !_sameTabOrder(initialTabs, currentTabs)) {
      _animateTabReorder(currentTabs, initialTabs);
      _applyTabOrderLocally(initialTabs);
    }
  }

  void _clearTabDragState() {
    _tabDragOverlayEntry?.remove();
    _tabDragOverlayEntry = null;
    _tabDragTabs = null;
    _tabDragInitialTabs = null;
    if (_draggingTabId != null) {
      _draggingTabId = null;
      if (mounted) setState(() {});
    }
  }

  bool _sameTabOrder(List<TabEntity> a, List<TabEntity> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  void _updateTabOrderDuringDrag(double pointerX) {
    final tabs = _tabDragTabs;
    final draggedId = _draggingTabId;
    if (tabs == null || draggedId == null) return;
    final currentIndex = tabs.indexWhere((tab) => tab.id == draggedId);
    if (currentIndex < 0) return;

    // 隣のタブの中心を越えたときだけ入れ替える。右端・左端を越えて
    // ドラッグしても端で止まり、高速な往復切り替えは起きない。
    int targetIndex = currentIndex;
    while (targetIndex < tabs.length - 1) {
      final nextRect = _tabSlotRectAt(targetIndex + 1);
      if (nextRect == null || pointerX < nextRect.center.dx) break;
      targetIndex++;
    }
    while (targetIndex > 0) {
      final prevRect = _tabSlotRectAt(targetIndex - 1);
      if (prevRect == null || pointerX > prevRect.center.dx) break;
      targetIndex--;
    }
    if (targetIndex == currentIndex) return;

    final reordered = List<TabEntity>.from(tabs);
    final moved = reordered.removeAt(currentIndex);
    reordered.insert(targetIndex, moved);
    _animateTabReorder(tabs, reordered);
    _tabDragTabs = reordered;
    _applyTabOrderLocally(reordered);
  }

  /// 並び替え前後のスロット位置から、各タブを旧位置から新位置へ
  /// スライドさせるためのアニメーションを開始する。
  void _animateTabReorder(
    List<TabEntity> oldTabs,
    List<TabEntity> newTabs,
  ) {
    final oldRects = <int, Rect>{};
    for (var i = 0; i < oldTabs.length; i++) {
      final id = oldTabs[i].id;
      if (id == null) continue;
      final rect = _tabSlotRectAt(i);
      if (rect != null) oldRects[id] = rect;
    }
    if (oldRects.isEmpty || newTabs.isEmpty) {
      _tabReorderStartOffsets = {};
      return;
    }
    final firstId = oldTabs.first.id;
    final firstRect = firstId == null ? null : oldRects[firstId];
    if (firstRect == null) {
      _tabReorderStartOffsets = {};
      return;
    }

    final double labelPadding =
        _currentMode == AppMode.sort ? 4.0 : 16.0;
    double left = firstRect.left - labelPadding;
    final newCenters = <int, double>{};
    for (final tab in newTabs) {
      final id = tab.id;
      if (id == null) continue;
      final double rowWidth = oldRects[id]?.width ?? firstRect.width;
      newCenters[id] = left + labelPadding + rowWidth / 2;
      left += rowWidth + labelPadding * 2;
    }

    final double currentT = _tabReorderController.isAnimating
        ? _tabReorderCurve.transform(_tabReorderController.value)
        : 1.0;
    final offsets = <int, double>{};
    for (final tab in newTabs) {
      final id = tab.id;
      if (id == null) continue;
      final oldRect = oldRects[id];
      final newCenter = newCenters[id];
      if (oldRect == null || newCenter == null) continue;
      final residual =
          (_tabReorderStartOffsets[id] ?? 0.0) * (1.0 - currentT);
      final double delta = oldRect.center.dx - newCenter + residual;
      if (delta.abs() > 0.01) offsets[id] = delta;
    }
    _tabReorderStartOffsets = offsets;
    _tabReorderController.forward(from: 0);
  }

  void _applyTabOrderLocally(List<TabEntity> reordered) {
    final activeId = _activeTabId;
    final newActiveIndex = activeId == null
        ? -1
        : reordered.indexWhere((tab) => tab.id == activeId);
    setState(() {
      _tabsOverride = reordered;
      _tabsFuture = Future.value(reordered);
      if (newActiveIndex >= 0) {
        _currentTabIndex = newActiveIndex;
      }
    });
    final controller = _tabController;
    if (controller != null && newActiveIndex >= 0) {
      if (controller.index != newActiveIndex) {
        controller.index = newActiveIndex;
      }
    }
  }

  Future<void> _persistTabOrder(List<TabEntity> tabs) async {
    try {
      await _tabDao.updateAllTabOrders(tabs);
    } catch (e) {
      debugPrint('タブの並び替えに失敗しました: $e');
      if (mounted) {
        ShowErrorSnackbar.show(context, 'タブを並び替えできませんでした');
      }
    }
  }

  Widget _buildTabDragOverlay(
    TabEntity tab,
    double width,
    bool isSelected,
  ) {
    final fontFamily =
        widget.useGoogleFonts ? GoogleFonts.notoSansJp().fontFamily : null;
    return ValueListenableBuilder<Offset>(
      valueListenable: _tabDragPosition,
      builder: (context, position, child) {
        return Positioned(
          left: position.dx,
          top: position.dy,
          width: width,
          height: _tabChipHeight,
          child: IgnorePointer(
            child: Material(
              key: const ValueKey('tab_drag_proxy'),
              elevation: 8,
              shadowColor: Colors.black45,
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(_tabChipRadius),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected
                      ? KifTileStyle.selectedTabBackground
                      : KifTileStyle.background,
                  borderRadius: BorderRadius.circular(_tabChipRadius),
                ),
                child: Text(
                  tab.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 14,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected
                        ? Colors.white
                        : KifTileStyle.secondaryText,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }



  /// 選択中のタブがタブバー内に収まるまで横スクロールする。
  void _ensureSelectedTabVisible() {
    final index = _tabController?.index ?? _currentTabIndex;
    if (index < 0 || index >= _tabSlotKeys.length) return;
    final tabContext = _tabSlotKeys[index].currentContext;
    if (tabContext == null) return;
    Scrollable.ensureVisible(
      tabContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _refresh() {
    _syncTabIndex();
    setState(() {
      _loadTabs();
    });

    _tabsFuture.then((tabs) {
      if (tabs.isNotEmpty && _currentTabIndex < tabs.length) {
        final currentTabId = tabs[_currentTabIndex].id;
        final currentState = _listKeys[currentTabId]?.currentState;
        if (currentState != null) {
          currentState.refreshFromParent();
        }
      }
    });
  }

  Widget _buildKifList(TabEntity tab, List<TabEntity> tabs) {
    final tabId = tab.id!;
    final key = _listKeys.putIfAbsent(
      tabId,
      () => GlobalKey<KifListWidgetState>(),
    );
    final selectedIds =
        _selectedKifIdsByTab.putIfAbsent(tabId, () => <int>{});
    return KifListWidget(
      key: key,
      tabId: tabId,
      mode: _currentMode,
      onRefresh: _refresh,
      onAddKifPressed: () => _onAddKifPressed(context, tab.id!),
      kifDao: widget.kifDao,
      initiallySelectedKifIds: selectedIds,
      onSelectionChanged: (ids) {
        _selectedKifIdsByTab[tabId] = Set.of(ids);
        final state = _listKeys[tabId]?.currentState;
        if (state != null) {
          _tabKifCounts[tabId] = state.kifCount;
        }
        setState(() {});
      },
      onSortDragStart: _handleSortDragStart,
      onSortDragUpdate: _handleSortDragUpdate,
      onSortDragEnd: (kif, globalPosition) =>
          _handleSortDragEnd(kif, globalPosition, tabs),
    );
  }

  // 全タブ合計の選択件数を取得
  int _getSelectedCount(List<TabEntity> tabs) {
    if (tabs.isEmpty || _currentMode != AppMode.delete) return 0;
    var total = 0;
    for (final tab in tabs) {
      total += _selectedKifIdsByTab[tab.id!]?.length ?? 0;
    }
    return total;
  }

  /// タブ内の棋譜を全選択／全解除する。
  ///
  /// まだ開いていないタブでも操作できるよう、一覧が未生成の場合は
  /// 棋譜を読み込んで選択状態を親側で保持する。
  Future<void> _toggleTabSelection(TabEntity tab) async {
    final tabId = tab.id!;
    final state = _listKeys[tabId]?.currentState;
    if (state != null) {
      state.toggleSelectAll();
      return;
    }
    final kifs = await _kifDao.getKifsByTab(tabId);
    if (!mounted) return;
    final ids = kifs.map((kif) => kif.id).whereType<int>().toSet();
    setState(() {
      _tabKifCounts[tabId] = ids.length;
      final selected =
          _selectedKifIdsByTab.putIfAbsent(tabId, () => <int>{});
      if (ids.isNotEmpty && selected.containsAll(ids)) {
        selected.clear();
      } else {
        selected
          ..clear()
          ..addAll(ids);
      }
    });
  }

  /// 全タブで選択されている棋譜をまとめて削除する。
  Future<void> _deleteSelectedKifsAcrossTabs(List<TabEntity> tabs) async {
    final selectedByTab = <int, Set<int>>{};
    final allSelectedIds = <int>[];
    for (final tab in tabs) {
      final ids = _selectedKifIdsByTab[tab.id!] ?? const <int>{};
      if (ids.isEmpty) continue;
      selectedByTab[tab.id!] = Set.of(ids);
      allSelectedIds.addAll(ids);
    }
    if (allSelectedIds.isEmpty) return;

    showDeleteSelectedKifsDialog(context, allSelectedIds.length, () async {
      await _kifDao.deleteKifs(allSelectedIds);
      for (final tabId in selectedByTab.keys) {
        final state = _listKeys[tabId]?.currentState;
        state?.clearSelection();
        _selectedKifIdsByTab[tabId]?.clear();
        // 削除したタブが現在表示されていなくても、次に開いたときに
        // 古い一覧が残らないよう再読み込みする。
        state?.refreshFromParent();
      }
      if (mounted) _refresh();
    });
  }

  void _cancelEdgeTimer() {
    _edgeSwitchTimer?.cancel();
    _edgeSwitchTimer = null;
  }

  void _handleSortDragStart(int tabId) {
    if (_currentMode != AppMode.sort || _isSortDragging) return;
    _cancelEdgeTimer();
    _edgeDirection = 0;
    _sortTabSwitched = false;
    _sortSourceTabId = tabId;
    _clearExternalSortInsertion();
    setState(() {
      _isSortDragging = true;
    });
  }

  /// 現在のタブ以外の一覧に残っている、外部ドラッグの挿入表示を消す。
  ///
  /// [exceptTabId] を渡すと、そのタブの一覧だけは挿入表示を残す。
  /// 別タブへのドロップ確定時、移動先の隙間を実データ反映まで保つために使う。
  void _clearExternalSortInsertion({int? exceptTabId}) {
    for (final entry in _listKeys.entries) {
      if (entry.key == exceptTabId) continue;
      entry.value.currentState?.clearExternalInsertion();
    }
  }

  /// 別タブへ切り替えた後のドラッグ位置を、表示中の一覧へ伝えて
  /// 挿入位置の隙間を出させる。ドラッグ元の一覧では通常の
  /// Reorderable のフィードバックに任せる。
  void _updateExternalSortInsertion(Offset globalPosition) {
    final sourceTabId = _sortSourceTabId;
    final activeTabId = _activeTabId;
    if (sourceTabId == null ||
        activeTabId == null ||
        activeTabId == sourceTabId) {
      _clearExternalSortInsertion();
      return;
    }
    // ドラッグ中カードの実体位置。ポインタ位置だけでなくカードの重なりで
    // 同一タブ内と同じ挿入判定を行うために使う。
    final draggedRect =
        _listKeys[sourceTabId]?.currentState?.dragRectAt(globalPosition);
    for (final entry in _listKeys.entries) {
      final state = entry.value.currentState;
      if (state == null) continue;
      if (entry.key == activeTabId) {
        state.updateExternalInsertion(
          globalPosition,
          draggedRect: draggedRect,
        );
      } else {
        state.clearExternalInsertion();
      }
    }
  }

  /// ドラッグ中のポインタ位置から、一覧の左右端ゾーンに留まっているかを
  /// 判定し、タブ切り替えのタイマーを制御する。
  void _handleSortDragUpdate(Offset globalPosition) {
    if (_currentMode != AppMode.sort || !_isSortDragging) return;

    final renderObject = _listAreaKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.attached) return;
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;

    int direction = 0;
    if (globalPosition.dy >= rect.top && globalPosition.dy <= rect.bottom) {
      if (globalPosition.dx <= rect.left + _edgeZoneWidth) {
        direction = -1;
      } else if (globalPosition.dx >= rect.right - _edgeZoneWidth) {
        direction = 1;
      }
    }

    if (direction == 0) {
      _cancelEdgeTimer();
      _edgeDirection = 0;
      // 端ゾーンを離れたら、切り替え先のタブで挿入位置を表示する。
      _updateExternalSortInsertion(globalPosition);
      return;
    }

    // 端ゾーンではタブ切り替えを優先し、挿入表示は出さない。
    _clearExternalSortInsertion();

    // 同じ方向の端ゾーンに留まっている間は、進行中のタイマーを継続する。
    if (direction == _edgeDirection && _edgeSwitchTimer != null) return;

    _edgeDirection = direction;
    _scheduleEdgeSwitch(_edgeInitialDelay, direction);
  }

  /// [delay] 後に隣のタブへ切り替え、端ゾーンに留まり続ける限り
  /// 約0.7秒間隔で次のタブへ送る。
  void _scheduleEdgeSwitch(Duration delay, int direction) {
    _cancelEdgeTimer();
    _edgeSwitchTimer = Timer(delay, () {
      _edgeSwitchTimer = null;
      if (!mounted || !_isSortDragging || _edgeDirection != direction) return;
      final didSwitch = _switchTabInDirection(direction);
      if (didSwitch) {
        _scheduleEdgeSwitch(_edgeRepeatInterval, direction);
      } else {
        // 先頭／末尾のタブに達したらそれ以上進めない。
        _edgeDirection = 0;
      }
    });
  }

  bool _switchTabInDirection(int direction) {
    final controller = _tabController;
    if (controller == null) return false;
    final nextIndex = controller.index + direction;
    if (nextIndex < 0 || nextIndex >= controller.length) return false;
    controller.animateTo(nextIndex);
    _sortTabSwitched = true;
    if (mounted) {
      setState(() {
        _currentTabIndex = nextIndex;
      });
    }
    return true;
  }

  /// 並び替えモードのドラッグ終了を処理する。
  ///
  /// 戻り値が true の場合は、呼び出し元の一覧側の並び替え処理を抑止する。
  bool _handleSortDragEnd(
    KifEntity kif,
    Offset? globalPosition,
    List<TabEntity> tabs,
  ) {
    _cancelEdgeTimer();
    _edgeDirection = 0;
    final hadSwitched = _sortTabSwitched;
    _sortTabSwitched = false;

    final wasDragging = _isSortDragging;
    if (_isSortDragging) {
      setState(() {
        _isSortDragging = false;
      });
    }
    if (!wasDragging || _currentMode != AppMode.sort) {
      _clearExternalSortInsertion();
      _sortSourceTabId = null;
      return false;
    }

    // キャンセル時はタブ移動しない（切り替え済みなら内部並び替えのみ抑止）。
    if (globalPosition == null) {
      _clearExternalSortInsertion();
      _sortSourceTabId = null;
      return hadSwitched;
    }

    final controller = _tabController;
    if (controller == null) {
      _clearExternalSortInsertion();
      _sortSourceTabId = null;
      return false;
    }
    final index = controller.index;
    if (index < 0 || index >= tabs.length) {
      _clearExternalSortInsertion();
      _sortSourceTabId = null;
      return false;
    }

    final targetTab = tabs[index];
    final targetTabId = targetTab.id;
    if (targetTabId == null || targetTabId == kif.tabId) {
      // 同じタブ内での並び替えは従来どおり一覧側に任せる。
      _clearExternalSortInsertion();
      _sortSourceTabId = null;
      return hadSwitched;
    }

    final targetState = _listKeys[targetTabId]?.currentState;
    // ドラッグ中カードの実体位置（挿入位置の判定に使う）。
    final draggedRect =
        _listKeys[kif.tabId]?.currentState?.dragRectAt(globalPosition);
    // 切り替え先で表示した位置（隙間）を優先し、無ければ座標から求める。
    final insertionIndex = targetState?.externalInsertionIndex ??
        targetState?.insertionIndexAtGlobal(
          globalPosition,
          draggedRect: draggedRect,
        );
    // 移動先の挿入用の隙間はここでは消さない。実データが反映される瞬間に
    // 隙間を消してシフトを即座にゼロへ戻すことで、ドロップ時にカードが
    // 一瞬散らばるのを防ぐ（KifListWidget 側で処理する）。
    _clearExternalSortInsertion(exceptTabId: targetTabId);
    _sortSourceTabId = null;
    _moveKifToTab(kif, targetTabId, tabs, insertionIndex);
    return true;
  }

  /// 並び替えモードで別タブへ移動された棋譜を、指定位置へ挿入する。
  Future<void> _moveKifToTab(
    KifEntity kif,
    int targetTabId,
    List<TabEntity> tabs, [
    int? targetIndex,
  ]) async {
    final targetTabs = tabs.where((t) => t.id == targetTabId).toList();
    if (targetTabs.isEmpty) {
      _listKeys[targetTabId]?.currentState?.clearExternalInsertion();
      return;
    }
    final fromTabId = kif.tabId;
    try {
      // 未保存の同一タブ内並び替えを先に確定させ、残りの順序を保つ。
      final fromState = _listKeys[fromTabId]?.currentState;
      await fromState?.persistOrder();
      // 挿入位置の基準になる移動先の並び順も確定させる。
      final targetState = _listKeys[targetTabId]?.currentState;
      if (targetIndex != null) {
        await targetState?.persistOrder();
      }
      await _kifDao.moveKifToTab(
        kif,
        targetTabId,
        targetIndex: targetIndex,
      );
      if (!mounted) return;
      _listKeys[fromTabId]?.currentState?.refreshFromParent();
      _listKeys[targetTabId]?.currentState?.refreshFromParent();
    } catch (e) {
      debugPrint('棋譜のタブ移動に失敗しました: $e');
      // 移動できなかった場合は、残したままの挿入用の隙間を閉じる。
      _listKeys[targetTabId]?.currentState?.clearExternalInsertion();
      if (mounted) ShowErrorSnackbar.show(context, '棋譜を移動できませんでした');
    }
  }

  /// テンプレート文字列からタグ（{先手} 等）を置換するヘルパー関数
  String _applyTemplate(String template, Map<String, String> values) {
    String result = template;
    values.forEach((key, value) {
      result = result.replaceAll('{$key}', value);
    });
    return result;
  }

  Future<void> _onAddKifPressed(BuildContext context, int tabId) async {
    final dao = _kifDao;
    final settings = AppSettings();
    
    final currentKifCount = await dao.getTotalKifCount();
    final kifLimit = (settings.get('kifLimit') ?? defaultKifLimit) as int;
    if (currentKifCount >= kifLimit) {
      if (context.mounted) {
        KifRewardSetting(settings: settings).showConfirmationDialog(context);
      }
      return;
    }

    // 設定された自動フォーマットテンプレートの取得
    final String titleTemplate = settings.get<String>('kifTitle');
    final String detailTemplate = settings.get<String>('kifDetail');

    // 新規作成時の初期値マッピング（ファイル読み込み前のためプレースホルダー値を設定）
    final Map<String, String> defaultHeaderValues = {
      '先手': '先手',
      '後手': '後手',
      '棋戦': '棋戦未設定',
      '戦型': '戦型未設定',
      '対局日': '',
      '日時': '',
    };

    final initialTitle = _applyTemplate(titleTemplate, defaultHeaderValues);
    final initialDetail = _applyTemplate(detailTemplate, defaultHeaderValues);

    final maxKifId = await dao.getMaxKifId(tabId);
    final kif = KifEntity(
      tabId: tabId,
      kifId: maxKifId + 1,
      title: initialTitle,
      detail: initialDetail,
      kifOrder: maxKifId + 1,
      kifPath: '',
      color: KifColors.resolveDefaultColor(settings),
    );

    final insertedId = await dao.insertKif(kif);

    final createdKif = KifEntity(
      id: insertedId,
      tabId: kif.tabId,
      kifId: kif.kifId,
      title: kif.title,
      detail: kif.detail,
      kifOrder: kif.kifOrder,
      kifPath: kif.kifPath,
      color: kif.color,
    );

    if (!context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KifEditorPage(
          kifEntity: createdKif,
          isNewlyCreated: true,
          kifDao: dao,
        ),
      ),
    ).then((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _settingsListenable.removeListener(_onSettingsChanged);
    BackupService.restoreRevision.removeListener(_onRestoreCompleted);
    _cancelEdgeTimer();
    _tabDragOverlayEntry?.remove();
    _tabDragOverlayEntry = null;
    _tabDragPosition.dispose();
    _editTabPillRepaint.dispose();
    _tabReorderController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchAnimationController.dispose();
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TabEntity>>(
      future: _tabsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && _tabController == null) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final snapshotTabs = snapshot.data ?? [];
        final tabs = _tabsOverride ?? snapshotTabs;
        while (_tabSlotKeys.length < tabs.length) {
          _tabSlotKeys.add(GlobalKey());
        }
        if (_tabSlotKeys.length > tabs.length) {
          _tabSlotKeys.removeRange(tabs.length, _tabSlotKeys.length);
        }
        final selectedCount = _getSelectedCount(tabs);
        final hasSelection = selectedCount > 0;

        if (_tabController == null || _tabController!.length != tabs.length) {
          _tabController?.dispose();
          
          if (_currentTabIndex >= tabs.length) {
            _currentTabIndex = tabs.isEmpty ? 0 : tabs.length - 1;
          }

          _tabController = TabController(
            length: tabs.length,
            vsync: this,
            initialIndex: _currentTabIndex,
          );

          _tabController!.addListener(() {
            if (!_tabController!.indexIsChanging) {
              setState(() {
                _currentTabIndex = _tabController!.index;
              });
            }
          });
        }

        final activeIndex = _tabController!.index;
        _activeTabId = tabs.isNotEmpty &&
                activeIndex >= 0 &&
                activeIndex < tabs.length
            ? tabs[activeIndex].id
            : null;
        final bool useInlineSelectedBadge =
            _currentMode == AppMode.sort &&
                (_draggingTabId != null ||
                    _tabReorderController.isAnimating);

        return PopScope(
          // 検索中は戻る操作で検索を閉じる。編集・並び替え・削除モードでは
          // 戻る操作で画面を閉じず、通常モードに戻す。
          canPop: _currentMode == AppMode.normal && !_isSearching,
          onPopInvokedWithResult: (bool didPop, dynamic result) {
            if (didPop) return;
            if (_isSearching) {
              _closeSearch();
              return;
            }
            if (_currentMode != AppMode.normal) {
              _updateMode(AppMode.normal);
            }
          },
          child: Stack(
            key: _rootStackKey,
            children: [
              Scaffold(
          backgroundColor: KifTileStyle.contentBackground,
          drawer: const HomeDrawer(),
          appBar: AppBar(
            backgroundColor: KifTileStyle.background,
            foregroundColor: KifTileStyle.primaryText,
            // 全モード・全表示形式で、リストをスクロールしても
            // ヘッダーをグレーに変えず白のまま保つ。
            scrolledUnderElevation: 0,
            // スクロール時の tint で背景色が変わらないようにする。
            surfaceTintColor: Colors.transparent,
            titleSpacing: _isSearching ? 0 : NavigationToolbar.kMiddleSpacing,
            automaticallyImplyLeading:
                !_isSearching && _currentMode == AppMode.normal,
            leading: _isSearching
                ? IconButton(
                    icon: const Icon(Icons.arrow_back),
                    tooltip: '検索を閉じる',
                    onPressed: _closeSearch,
                  )
                : null,
            title: _isSearching
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      if (_currentMode != AppMode.normal) ...[
                        ModeBadge(mode: _currentMode),
                      ],
                    ],
                  ),
            actions: <Widget>[
                if (!_isSearching && _currentMode != AppMode.normal) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 削除モードでは削除を下部バッジに一本化し、
                    // ヘッダー右端にモードを抜ける × のみを置く。
                    if (_currentMode == AppMode.delete)
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _updateMode(AppMode.normal);
                        },
                      )
                    else
                      IconButton(
                        icon: const Icon(Icons.check),
                        onPressed: () async {
                          if (_currentMode == AppMode.sort) {
                            if (tabs.isEmpty) {
                              _updateMode(AppMode.normal);
                              return;
                            }
                            final currentTabId = tabs[_currentTabIndex].id;
                            final state = _listKeys[currentTabId]?.currentState;
                            
                            if (state == null || state.isKifEmpty) {
                              _updateMode(AppMode.normal);
                              return;
                            }
                            
                            await state.saveOrder();
                            if (mounted) ShowSuccessSnackbar.show(context, "並び順を更新しました");
                            _updateMode(AppMode.normal);
                          } else if (_currentMode == AppMode.edit) {
                            _updateMode(AppMode.normal);
                          }
                        },
                      ),
                  ],
                )
              ] else if (!_isSearching) ...[
                MenuAnchor(
                  style: AppPopupMenuStyle.menuStyle,
                  builder: (BuildContext context, MenuController controller, Widget? child) {
                    return IconButton(
                      icon: const Icon(
                        Icons.add,
                        color: KifTileStyle.primaryText,
                      ),
                      tooltip: '追加',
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
                    MenuItemButton(
                      style: AppPopupMenuStyle.itemStyle,
                      leadingIcon: const Icon(
                        Icons.create_new_folder_outlined,
                        size: 20,
                      ),
                      onPressed: () => showAddTabDialog(context, _refresh),
                      child: const Text('タブを追加'),
                    ),
                    if (tabs.isNotEmpty)
                      MenuItemButton(
                        style: AppPopupMenuStyle.itemStyle,
                        leadingIcon: const Icon(
                          Icons.note_add_outlined,
                          size: 20,
                        ),
                        onPressed: () => _onAddKifPressed(context, tabs[_currentTabIndex].id!),
                        child: const Text('棋譜を追加'),
                      ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.search, key: _searchIconKey),
                  tooltip: '検索',
                  onPressed: _startSearch,
                ),
                if (_settings.showHomeHeaderEdit)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: '編集',
                    onPressed: tabs.isNotEmpty
                        ? () => _updateMode(AppMode.edit)
                        : null,
                  ),
                if (_settings.showHomeHeaderSort)
                  IconButton(
                    icon: const Icon(Icons.swap_vert_outlined),
                    tooltip: '並び替え',
                    onPressed: tabs.isNotEmpty
                        ? () => _updateMode(AppMode.sort)
                        : null,
                  ),
                if (_settings.showHomeHeaderDelete)
                  MenuAnchor(
                    style: AppPopupMenuStyle.menuStyle,
                    builder: (BuildContext context, MenuController controller, Widget? child) {
                      return IconButton(
                        icon: const Icon(Icons.delete_outlined),
                        tooltip: '削除',
                        onPressed: tabs.isNotEmpty
                            ? () {
                                if (controller.isOpen) {
                                  controller.close();
                                } else {
                                  controller.open();
                                }
                              }
                            : null,
                      );
                    },
                    menuChildren: [
                      MenuItemButton(
                        style: AppPopupMenuStyle.itemStyle,
                        onPressed: () => showDeleteTabsDialog(
                          context,
                          tabs,
                          _refresh,
                          tabDao: widget.tabDao,
                        ),
                        child: const Text('タブを削除する'),
                      ),
                      MenuItemButton(
                        style: AppPopupMenuStyle.itemStyle,
                        onPressed: () => _updateMode(AppMode.delete),
                        child: const Text('棋譜を削除する'),
                      ),
                    ],
                  ),
                if (!_settings.showHomeHeaderEdit ||
                    !_settings.showHomeHeaderSort ||
                    !_settings.showHomeHeaderDelete)
                  HomeHeaderMoreMenu(
                    showEditInHeader: _settings.showHomeHeaderEdit,
                    showSortInHeader: _settings.showHomeHeaderSort,
                    showDeleteInHeader: _settings.showHomeHeaderDelete,
                    enabled: tabs.isNotEmpty,
                    onEdit: () => _updateMode(AppMode.edit),
                    onSortKifs: () => _updateMode(AppMode.sort),
                    onDeleteTabs: () => showDeleteTabsDialog(
                      context,
                      tabs,
                      _refresh,
                      tabDao: widget.tabDao,
                    ),
                    onDeleteKifs: () => _updateMode(AppMode.delete),
                  ),
              ]
            ],
            bottom: tabs.isEmpty || _isSearching
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(48.0),
                    child: ColoredBox(
                      color: KifTileStyle.background,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (_currentMode == AppMode.edit) {
                            _editTabPillRepaint.value++;
                          }
                          return false;
                        },
                        child: Stack(
                          key: _editTabBarLayerKey,
                          fit: StackFit.passthrough,
                          children: [
                            if (_currentMode == AppMode.edit)
                              Positioned.fill(
                                child: ClipRect(
                                  child: CustomPaint(
                                    key: const ValueKey(
                                      'edit_tab_pill_background',
                                    ),
                                    painter: EditTabPillPainter(
                                      slotKeys: _tabSlotKeys,
                                      layerKey: _editTabBarLayerKey,
                                      tabController: _tabController!,
                                      color: KifTileStyle.background,
                                      borderColor: KifTileStyle.cardBorder,
                                      borderRadius: _tabChipRadius,
                                      repaint: Listenable.merge([
                                        _editTabPillRepaint,
                                        _tabController!,
                                        _tabController!.animation!,
                                      ]),
                                    ),
                                  ),
                                ),
                              ),
                            TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        // 編集・並び替えモードではタブ内にピルを描くため、
                        // 左右パディングを調整してタブ幅を維持する。
                        labelPadding: _currentMode == AppMode.sort ||
                                _currentMode == AppMode.edit
                            ? const EdgeInsets.symmetric(horizontal: 4)
                            : null,
                        // 選択中タブは #333333 背景の角丸バッジ＋白文字で表示し、
                        // 未選択は白背景・グレー文字。
                        labelColor: Colors.white,
                        unselectedLabelColor: KifTileStyle.secondaryText,
                        labelStyle: widget.useGoogleFonts
                            ? GoogleFonts.notoSansJp(fontWeight: FontWeight.bold)
                            : const TextStyle(fontWeight: FontWeight.bold),
                        unselectedLabelStyle: widget.useGoogleFonts
                            ? GoogleFonts.notoSansJp(fontWeight: FontWeight.normal)
                            : const TextStyle(fontWeight: FontWeight.normal),
                        indicator: BoxDecoration(
                          color: useInlineSelectedBadge
                              ? Colors.transparent
                              : KifTileStyle.selectedTabBackground,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicatorPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        // 押下時の波紋・ハイライト（影）は表示しない。
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: const WidgetStatePropertyAll<Color>(
                          Colors.transparent,
                        ),
                        dividerColor: Colors.transparent,
                        tabs: tabs.asMap().entries.map((entry) {
                          final int index = entry.key;
                          final TabEntity t = entry.value;
                          final tabId = t.id!;
                          final tabState = _listKeys[tabId]?.currentState;
                          final selectedIds =
                              _selectedKifIdsByTab[tabId] ?? const <int>{};
                          final int tabKifCount = tabState?.kifCount ??
                              _tabKifCounts[tabId] ??
                              0;
                          final bool canSelectTab = tabState == null ||
                              tabState.kifCount > 0;
                          final bool? tabSelectionValue =
                              selectedIds.isEmpty
                                  ? false
                                  : tabKifCount > 0 &&
                                          selectedIds.length >= tabKifCount
                                      ? true
                                      : null;
                          final row = Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_currentMode == AppMode.delete)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      key: ValueKey('tab_select_$tabId'),
                                      tristate: true,
                                      value: tabSelectionValue,
                                      onChanged: canSelectTab
                                          ? (_) => _toggleTabSelection(t)
                                          : null,
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ),
                              Text(t.title),
                              if (_currentMode == AppMode.edit) ...[
                                const SizedBox(width: 12),
                                AnimatedBuilder(
                                  animation: _tabController!.animation!,
                                  builder: (context, _) {
                                    final double progress = (1.0 -
                                            (_tabController!.animation!.value -
                                                    index)
                                                .abs())
                                        .clamp(0.0, 1.0)
                                        .toDouble();
                                    final Color dividerColor = Color.lerp(
                                      KifTileStyle.cardBorder,
                                      Colors.white24,
                                      progress,
                                    )!;
                                    final Color iconColor = Color.lerp(
                                      Colors.green,
                                      Colors.white,
                                      progress,
                                    )!;
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          key: ValueKey(
                                            'tab_edit_divider_$tabId',
                                          ),
                                          width: 1,
                                          height: 20,
                                          color: dividerColor,
                                        ),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () => showEditTabDialog(
                                            context,
                                            t,
                                            _refresh,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              2,
                                              4,
                                              2,
                                              4,
                                            ),
                                            child: Icon(
                                              Icons.edit_outlined,
                                              size: 20,
                                              color: iconColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ],
                          );
                          Widget tabRowVisual = row;
                          if (_currentMode == AppMode.edit) {
                            tabRowVisual = Container(
                              key: ValueKey('tab_edit_pill_$tabId'),
                              height: 36,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: row,
                            );
                          } else if (_currentMode == AppMode.sort) {
                            tabRowVisual = Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  if (useInlineSelectedBadge &&
                                      tabId == _activeTabId)
                                    Positioned(
                                      left: -12,
                                      right: -12,
                                      top: -7,
                                      bottom: -9,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: KifTileStyle
                                              .selectedTabBackground,
                                          borderRadius: BorderRadius.circular(
                                            _tabChipRadius,
                                          ),
                                        ),
                                      ),
                                    ),
                                  row,
                                ],
                              ),
                            );
                          }
                          final animatedRow = AnimatedBuilder(
                            key: _tabSlotKeys[index],
                            animation: _tabReorderController,
                            child: tabRowVisual,
                            builder: (context, child) {
                              final startOffset =
                                  _tabReorderStartOffsets[tabId] ?? 0.0;
                              final t = _tabReorderCurve
                                  .transform(_tabReorderController.value);
                              final dx = startOffset * (1.0 - t);
                              if (dx.abs() < 0.01) return child!;
                              return Transform.translate(
                                offset: Offset(dx, 0),
                                child: child,
                              );
                            },
                          );
                          if (_currentMode != AppMode.sort) {
                            return Tab(child: animatedRow);
                          }
                          return Tab(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onLongPressStart: (details) =>
                                  _handleTabSortDragStart(
                                    context,
                                    tabs,
                                    index,
                                    details,
                                  ),
                              onLongPressMoveUpdate:
                                  _handleTabSortDragUpdate,
                              onLongPressEnd: _handleTabSortDragEnd,
                              onLongPressCancel: _handleTabSortDragCancel,
                              child: Opacity(
                                opacity: _draggingTabId == tabId ? 0.25 : 1.0,
                                child: animatedRow,
                              ),
                            ),
                          );
                        }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          body: SafeArea(
            child: Stack(
              key: _listAreaKey,
              // バッジはバッジ本体の分だけ領域を占め、
              // 左右には余分な領域を確保しない。
              alignment: Alignment.bottomCenter,
              children: [
                const SizedBox.expand(),
                Offstage(
                  offstage: _isSearching,
                  child: tabs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 40.0),
                          child: OutlinedButton.icon(
                            onPressed: () => showAddTabDialog(context, _refresh),
                            icon: const Icon(Icons.add, size: 20),
                            label: const Text(
                              'タブを追加する',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: KifTileStyle.appleBlue,
                              foregroundColor: Colors.white,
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
                      )
                    : _currentMode == AppMode.sort
                        // 並び替え中は全タブをレイアウトしたまま、
                        // タブ切り替え時は横方向へスライドさせる。
                        // ドラッグ元が画面外でもジオメトリを保てるため、
                        // カードを掴んだままタブをまたげる。
                        ? SortTabSlideView(
                            controller: _tabController!,
                            // カードを掴んでいないときだけ横スワイプで
                            // タブ移動できるようにする。
                            swipeEnabled: !_isSortDragging,
                            children: tabs
                                .map((t) => _buildKifList(t, tabs))
                                .toList(),
                          )
                        : TabBarView(
                            controller: _tabController,
                            physics: const BouncingScrollPhysics(),
                            children: tabs
                                .map((t) => _buildKifList(t, tabs))
                                .toList(),
                          ),
                ),
                if (_isSearching)
                  Positioned.fill(
                    child: ColoredBox(
                      color: KifTileStyle.contentBackground,
                      child: _buildSearchResults(),
                    ),
                  ),
                if (_currentMode == AppMode.sort)
                  IgnorePointer(
                    child: Padding(
                      key: const ValueKey('sort_guide_badge_overlay'),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SortGuideBadge(
                        useGoogleFonts: widget.useGoogleFonts,
                      ),
                    ),
                  ),
                if (_currentMode == AppMode.delete && hasSelection)
                  Padding(
                    key: const ValueKey('delete_selection_badge_overlay'),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DeleteSelectionBadge(
                      selectedCount: selectedCount,
                      useGoogleFonts: widget.useGoogleFonts,
                      onTap: () => _deleteSelectedKifsAcrossTabs(tabs),
                    ),
                  ),
              ],
            ),
          ),
              ),
              if (_isSearching) _buildSearchBarOverlay(),
            ],
          ),
        );
      },
    );
  }
}

class _SearchRevealCurve extends Curve {
  const _SearchRevealCurve();

  @override
  double transformInternal(double t) {
    final eased = Curves.easeOutCubic.transform(t);
    final suction = 0.025 * math.sin(math.pi * t) * t;
    return eased + suction;
  }
}

class _SearchRevealClip extends SingleChildRenderObjectWidget {
  const _SearchRevealClip({required this.rect, super.child});

  final Rect rect;

  @override
  _RenderSearchRevealClip createRenderObject(BuildContext context) =>
      _RenderSearchRevealClip(rect);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSearchRevealClip renderObject,
  ) {
    renderObject.rect = rect;
  }
}

class _RenderSearchRevealClip extends RenderProxyBox {
  _RenderSearchRevealClip(this._rect);

  Rect _rect;

  set rect(Rect value) {
    if (value == _rect) return;
    _rect = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    context.pushClipRect(needsCompositing, offset, _rect, super.paint);
  }
}

/// 編集モードの全タブに白背景・枠線付きの角丸ピルを描く。
///
/// TabBar 本体より背面に置くことで、選択中タブの黒いインジケーターが
/// 通常モードと同じようにタブ間をスライドする様子を隠さずに表示する。
class EditTabPillPainter extends CustomPainter {
  EditTabPillPainter({
    required this.slotKeys,
    required this.layerKey,
    required this.tabController,
    required this.color,
    required this.borderColor,
    this.borderWidth = 1.0,
    required this.borderRadius,
    Listenable? repaint,
  }) : super(repaint: repaint);

  final List<GlobalKey> slotKeys;
  final GlobalKey layerKey;
  final TabController tabController;
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final layerBox = layerKey.currentContext?.findRenderObject();
    if (layerBox is! RenderBox || !layerBox.attached || !layerBox.hasSize) {
      return;
    }
    final layerOrigin = layerBox.localToGlobal(Offset.zero);
    final fillPaint = Paint()
      ..color = color
      ..isAntiAlias = true;
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..isAntiAlias = true;
    final selectedIndex = tabController.index;
    for (var i = 0; i < slotKeys.length; i++) {
      // 選択中タブはTabBarの黒いインジケーターが背景を覆うため、
      // 枠線や白背景を下に描かず、縁のずれが見えないようにする。
      if (i == selectedIndex) continue;
      final tabBox = slotKeys[i].currentContext?.findRenderObject();
      if (tabBox is! RenderBox || !tabBox.attached || !tabBox.hasSize) {
        continue;
      }
      final globalRect = tabBox.localToGlobal(Offset.zero) & tabBox.size;
      final localRect = globalRect.shift(
        Offset(-layerOrigin.dx, -layerOrigin.dy),
      );
      if (!localRect.overlaps(Offset.zero & size)) continue;
      final rrect = RRect.fromRectAndRadius(
        localRect,
        Radius.circular(borderRadius),
      );
      canvas.drawRRect(rrect, fillPaint);
      final inset = borderWidth / 2;
      final borderRRect = RRect.fromRectAndRadius(
        localRect.deflate(inset),
        Radius.circular(borderRadius - inset),
      );
      canvas.drawRRect(borderRRect, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant EditTabPillPainter oldDelegate) => true;
}
