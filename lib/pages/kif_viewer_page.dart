import 'dart:async';
import 'dart:convert';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:charset_converter/charset_converter.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/dao/position_appearance_dao.dart';
import 'package:kifdamari/database/dao/position_dao.dart';
import 'package:kifdamari/database/entity/position_appearance_entity.dart';
import 'package:kifdamari/logic/integrated_tree_service.dart';
import 'package:kifdamari/logic/kif_file_reader.dart';
import 'package:kifdamari/logic/kif_parser.dart';
import 'package:kifdamari/models/kif_tree.dart';
import 'package:kifdamari/pages/kif_editor_page.dart';
import 'package:kifdamari/snackbars/show_error_snackbar.dart';
import 'package:kifdamari/snackbars/show_success_snackbar.dart';
import 'package:kifdamari/widgets/app_popup_menu_style.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/appearance_sidebar.dart';
import 'package:kifdamari/widgets/large_overlay_dial.dart';
import 'package:kifdamari/widgets/kif_tree_view.dart';
import 'package:kifdamari/widgets/kif_board.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/logic/diagram_generator.dart';
import 'package:kifdamari/logic/thumbnail_manager.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:kifdamari/models/game_node.dart';

enum _CommentFace { kifComment, positionMemo }

class KifViewerPage extends StatefulWidget {
  final KifEntity kifEntity;
  final int initialMoveNumber;

  const KifViewerPage({super.key, required this.kifEntity, this.initialMoveNumber = 0});

  @override
  State<KifViewerPage> createState() => _KifViewerPageState();
}

class _KifViewerPageState extends State<KifViewerPage> with TickerProviderStateMixin {
  KifTree? kifTree;
  bool _isLoading = true;
  bool _isReversed = false;
  String? _rawKifContent;

  // 💡 ダイヤル操作用の変数
  double _dialRotation = 0.0;
  double _dialAccumulator = 0.0;
  bool _isOverlayDialActive = false; // コメント欄オーバーレイ表示フラグ
  final GlobalKey _overlayDialKey = GlobalKey();

  late KifEntity _currentKifEntity;

  bool _isSidebarOpen = false;
  bool _showGestureHint = false;

  bool _isLeftSidebarOpen = false;

  // 出現情報（現在局面の positionKey に紐づく出現一覧と、その棋譜の実体）
  String? _loadedPositionKey;
  List<PositionAppearanceEntity> _appearances = const [];
  Map<int, KifEntity> _kifById = const {};

  // 他棋譜ピルの表示状態。読み込み中は前の状態を保ち、有無が実際に変わった時だけ更新する。
  bool _hasOtherKifAppearance = false;

  final ScrollController _commentScrollController = ScrollController();

  _CommentFace _commentFace = _CommentFace.kifComment;
  GameNode? _lastCommentNode;
  double _commentSwipeDx = 0.0;

  @override
  void initState() {
    super.initState();
    _currentKifEntity = widget.kifEntity;
    _showGestureHint = !AppSettings().viewerGestureHintShown;
    _initKifData();
  }

  void _dismissGestureHint() {
    if (!_showGestureHint) return;
    setState(() {
      _showGestureHint = false;
    });
    unawaited(AppSettings().markViewerGestureHintShown());
  }

  @override
  void dispose() {
    _commentScrollController.dispose();
    super.dispose();
  }

  void _resetCommentFace() {
    _lastCommentNode = null;
    _commentFace = _CommentFace.kifComment;
    _commentSwipeDx = 0.0;
  }

  void _syncCommentFaceWithPosition() {
    final node = kifTree!.currentNode;
    if (identical(_lastCommentNode, node)) return;
    _lastCommentNode = node;
    _commentSwipeDx = 0.0;
  }

  void _setCommentFace(_CommentFace face) {
    if (_commentFace == face) return;
    setState(() {
      _commentFace = face;
      if (_commentScrollController.hasClients) {
        _commentScrollController.jumpTo(0);
      }
    });
  }

  void _handleCommentSwipeEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final dx = velocity.abs() > 100 ? velocity : _commentSwipeDx;
    _commentSwipeDx = 0.0;
    if (dx < -40) {
      _setCommentFace(_CommentFace.positionMemo);
    } else if (dx > 40) {
      _setCommentFace(_CommentFace.kifComment);
    }
  }

  Future<void> _initKifData() async {
    _resetCommentFace();
    final String? path = _currentKifEntity.kifPath;
    if (path == null || path.isEmpty) {
      setState(() {
        kifTree = KifTree.initial();
        _isLoading = false;
      });
      return;
    }

    try {
      final bytes = await KifFileReader.readBytes(path);

      if (bytes != null) {
        String content;

        try {
          content = utf8.decode(bytes, allowMalformed: false);
          debugPrint("UTF-8 で読み込みました");
        } catch (_) {
          content = await CharsetConverter.decode("Shift_JIS", bytes);
          debugPrint("Shift-JIS で読み込みました");
        }

        final tree = KifParser.decode(content);
        await IntegratedTreeService.registerKifTree(tree, kifId: _currentKifEntity.id);

        if (widget.initialMoveNumber > 0) {
          tree.jumpTo(widget.initialMoveNumber);
        }

        setState(() {
          kifTree = tree;
          _rawKifContent = content;
          _isLoading = false;
        });
      } else {
        throw Exception("ファイルが見つかりません");
      }
    } catch (e) {
      debugPrint("KIF解析エラー: $e");
      setState(() {
        kifTree = KifTree.initial();
        _isLoading = false;
      });
    }
  }

  Future<void> _handleMakeThumbnail() async {
    try {
      final uiImage = await DiagramGenerator.generate(
        kifTree!.currentNode.state,
      );

      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final Uint8List pngBytes = byteData.buffer.asUint8List();

        final savedPath = await ThumbnailManager.saveThumbnail(
          _currentKifEntity.tabId,
          _currentKifEntity.kifId,
          pngBytes,
        );

        final updatedKif = KifEntity(
          id: _currentKifEntity.id,
          tabId: _currentKifEntity.tabId,
          kifId: _currentKifEntity.kifId,
          title: _currentKifEntity.title,
          detail: _currentKifEntity.detail,
          kifOrder: _currentKifEntity.kifOrder,
          kifPath: _currentKifEntity.kifPath,
          imgPath: savedPath,
          color: _currentKifEntity.color,
          pendingTreeUri: _currentKifEntity.pendingTreeUri,
        );

        await KifDao().updateKif(updatedKif);
        _currentKifEntity = updatedKif;

        if (mounted) ShowSuccessSnackbar.show(context, "サムネイルを更新しました");
      }
    } catch (e) {
      if (mounted) ShowErrorSnackbar.show(context, "サムネイルの更新に失敗しました");
    }
  }

  Future<void> _shareKifData() async {
    if (kifTree == null) return;

    try {
      final String kifContent = KifParser.encode(kifTree!);
      final List<int> bytes = await CharsetConverter.encode("Shift_JIS", kifContent);

      final tempDir = await getTemporaryDirectory();
      final String fileName = "${_currentKifEntity.title.isEmpty ? DateTime.now().millisecondsSinceEpoch.toString() : _currentKifEntity.title}.kif";
      final tempFile = File(p.join(tempDir.path, fileName));
      await tempFile.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(tempFile.path)],
        subject: _currentKifEntity.title.isEmpty ? fileName : _currentKifEntity.title,
      );
    } catch (e) {
      debugPrint("KIF共有エラー: $e");
      if (mounted) {
        ShowErrorSnackbar.show(context, "棋譜の共有に失敗しました");
      }
    }
  }

  // ダイヤルの回転操作（ドラッグ計算）ロジック
  void _processDialPanUpdate(DragUpdateDetails details) {
    final renderBox = _overlayDialKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final center = renderBox.size.center(Offset.zero);
    final localPos = renderBox.globalToLocal(details.globalPosition);

    final x = localPos.dx - center.dx;
    final y = localPos.dy - center.dy;
    final dx = details.delta.dx;
    final dy = details.delta.dy;

    final dist = math.sqrt(x * x + y * y);
    final effectiveDist = math.max(dist, 10.0);

    final rotationDelta = (-y * dx + x * dy) / (effectiveDist * 35.0);

    setState(() {
      _dialRotation += rotationDelta;
      _dialAccumulator += rotationDelta;
    });

    final settings = AppSettings();
    final double threshold =
        settings.get<double>('dialDegreesPerMove') * math.pi / 180.0;

    while (_dialAccumulator >= threshold) {
      if (kifTree != null && kifTree!.currentNode.nextNodes.isNotEmpty) {
        setState(() {
          kifTree!.stepNext();
        });
        HapticFeedback.selectionClick();
      }
      _dialAccumulator -= threshold;
    }

    while (_dialAccumulator <= -threshold) {
      if (kifTree != null && kifTree!.currentNode.parent != null) {
        setState(() {
          kifTree!.stepBack();
        });
        HapticFeedback.selectionClick();
      }
      _dialAccumulator += threshold;
    }
  }

  // 現在局面の positionKey が変わっていたら、出現情報を再読み込みする
  void _refreshPositionInfoIfNeeded() {
    final key = kifTree?.currentNode.positionKey;
    if (key == null || key == _loadedPositionKey) return;
    _loadedPositionKey = key;
    // 読み込みが終わるまでピルの表示状態（前の局面の有無）を保持する。
    _loadPositionInfo(key);
  }

  Future<void> _loadPositionInfo(String key) async {
    try {
      final position = await PositionDao().getByKey(key);
      if (position == null) {
        if (!mounted || _loadedPositionKey != key) return;
        _applyLoadedPositionInfo(const [], const {});
        return;
      }
      final appearances = await PositionAppearanceDao().getByPositionId(position.id!);
      final kifs = await KifDao().getByIds(appearances.map((a) => a.kifId).toList());
      if (!mounted || _loadedPositionKey != key) return;
      _applyLoadedPositionInfo(appearances, {for (final k in kifs) k.id!: k});
    } catch (e) {
      debugPrint('出現情報の取得に失敗しました: $e');
      if (mounted && _loadedPositionKey == key) {
        _applyLoadedPositionInfo(const [], const {});
      }
    }
  }

  void _applyLoadedPositionInfo(
    List<PositionAppearanceEntity> appearances,
    Map<int, KifEntity> kifById,
  ) {
    final hasOtherKif = appearances.any((a) => a.kifId != _currentKifEntity.id);
    setState(() {
      _appearances = appearances;
      _kifById = kifById;
      // ピルの表示状態は有無が実際に変わった時だけ切り替える。
      if (_hasOtherKifAppearance != hasOtherKif) {
        _hasOtherKifAppearance = hasOtherKif;
      }
    });
  }

  void _openLeftSidebar() {
    setState(() {
      _isLeftSidebarOpen = true;
      _isSidebarOpen = false;
    });
  }

  void _openRightSidebar() {
    setState(() {
      _isSidebarOpen = true;
      _isLeftSidebarOpen = false;
    });
  }

  // 出現一覧の行タップ：その棋譜のその手数へジャンプする
  void _handleAppearanceTap(PositionAppearanceEntity appearance) async {
    final kif = _kifById[appearance.kifId];
    if (kif == null) return;

    if (appearance.kifId == _currentKifEntity.id) {
      // 自分の棋譜内なら、その局面のノードを探して直接選択する
      GameNode? target;
      final queue = Queue<GameNode>();
      queue.add(kifTree!.root);
      while (queue.isNotEmpty) {
        final node = queue.removeFirst();
        queue.addAll(node.nextNodes);
        if (node.positionKey == kifTree!.currentNode.positionKey &&
            node.moveNumber == appearance.moveNumber) {
          target = node;
          break;
        }
      }
      setState(() {
        _isLeftSidebarOpen = false;
        if (target != null) {
          kifTree!.currentNode = target;
          GameNode? temp = target;
          while (temp != null && temp.parent != null) {
            final parent = temp.parent!;
            parent.selectedBranchIndex = parent.nextNodes.indexOf(temp);
            temp = parent;
          }
        } else {
          kifTree!.jumpTo(appearance.moveNumber);
        }
      });
      return;
    }

    setState(() {
      _isLeftSidebarOpen = false;
    });
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KifViewerPage(
          kifEntity: kif,
          initialMoveNumber: appearance.moveNumber,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || kifTree == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    _refreshPositionInfoIfNeeded();
    _syncCommentFaceWithPosition();

    final bool showAdvanced = AppSettings().showAdvancedFeatures;
    final double sidebarWidth = MediaQuery.of(context).size.width * 0.85;

    return PopScope(
      canPop: !_isSidebarOpen,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        if (_isSidebarOpen) {
          setState(() {
            _isSidebarOpen = false;
          });
        }
      },
      child: Scaffold(
        body: Listener(
          onPointerDown: (_) => _dismissGestureHint(),
          child: Stack(
          children: [
          SafeArea(
            child: Column(
              children: [
                _buildPlayerAndKomaDai(
                  playerName: _isReversed ? (kifTree!.info['先手'] ?? '先手') : (kifTree!.info['後手'] ?? '後手'),
                  isSente: _isReversed,
                  isUpper: true,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: AspectRatio(
                    aspectRatio: 0.93,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        GestureDetector(
                          onTapUp: (details) {
                            final box = context.findRenderObject() as RenderBox?;
                            if (box == null) return;
                            final halfWidth = box.size.width / 2;

                            setState(() {
                              if (details.localPosition.dx > halfWidth) {
                                kifTree!.stepNext();
                              } else {
                                kifTree!.stepBack();
                              }
                            });
                          },
                          child: KifBoard(
                            state: kifTree!.currentNode.state,
                            isReversed: _isReversed,
                          ),
                        ),
                        if (_showGestureHint)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Center(child: _buildBoardGestureHint()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _buildPlayerAndKomaDai(
                  playerName: _isReversed ? (kifTree!.info['後手'] ?? '後手') : (kifTree!.info['先手'] ?? '先手'),
                  isSente: !_isReversed,
                  isUpper: false,
                ),
                // コメント欄＆ダイヤルオーバーレイ領域
                Expanded(
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    child: Stack(
                      children: [
                        _buildCommentPanel(),
                        // 💡 ドラッグ時にコメント欄の上に浮かび上がる文字なしシンプル大型ダイヤル
                        if (_isOverlayDialActive)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: _buildLargeOverlayDial(),
                              ),
                            ),
                          ),
                        if (_showGestureHint)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 12,
                            child: IgnorePointer(
                              child: Center(child: _buildDragGestureHint()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _buildControlPanel(),
              ],
            ),
          ),
          // 画面左端からの右スワイプで左サイドバーを開く
          if (showAdvanced)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 24,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 100) {
                    _openLeftSidebar();
                  }
                },
              ),
            ),
          // 出現する棋譜の左サイドバー（②の「出現一覧」を共用ウィジェットで再利用）
          if (showAdvanced)
            AppearanceSidebar(
              open: _isLeftSidebarOpen,
              appearances: _appearances,
              kifById: _kifById,
              isCurrent: (appearance) =>
                  appearance.kifId == _currentKifEntity.id &&
                  appearance.moveNumber == kifTree!.currentNode.moveNumber,
              onTap: _handleAppearanceTap,
              onClose: () {
                setState(() {
                  _isLeftSidebarOpen = false;
                });
              },
            ),
          if (_isSidebarOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _isSidebarOpen = false;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  color: Colors.black.withOpacity(0.4),
                ),
              ),
            ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            right: _isSidebarOpen ? 0 : -sidebarWidth,
            top: 0,
            bottom: 0,
            width: sidebarWidth,
            child: Material(
              elevation: 16,
              color: Colors.white,
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '棋譜ツリー',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              setState(() {
                                _isSidebarOpen = false;
                              });
                            },
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: KifTreeView(
                        rootNode: kifTree!.root,
                        currentNode: kifTree!.currentNode,
                        onNodeSelected: (selectedNode) {
                          setState(() {
                            kifTree!.currentNode = selectedNode;

                            GameNode? temp = selectedNode;
                            while (temp != null && temp.parent != null) {
                              final parent = temp.parent!;
                              parent.selectedBranchIndex = parent.nextNodes.indexOf(temp);
                              temp = parent;
                            }

                            _isSidebarOpen = false;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoardGestureHint() {
    return Container(
      key: const ValueKey('viewerBoardGestureHint'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        '右タップで進む／左タップで戻る',
        maxLines: 1,
        style: TextStyle(
          fontSize: 12,
          color: Color(0xFF6B7280),
          height: 1.2,
        ),
      ),
    );
  }

  Widget _buildDragGestureHint() {
    return Container(
      key: const ValueKey('viewerDragGestureHint'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'ドラッグで移動',
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          color: Color(0xFF6B7280),
          height: 1.2,
        ),
      ),
    );
  }

  Widget _buildCommentPanel() {
    final settings = AppSettings();
    final bool showAdvanced = settings.showAdvancedFeatures;
    final node = kifTree!.currentNode;
    final showPositionMemo =
        showAdvanced && _commentFace == _CommentFace.positionMemo;
    final hasPositionMemo = node.joinedPositionMemo.trim().isNotEmpty;

    final Widget content = Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.only(left: 12.0, top: 12.0, right: 12.0, bottom: 0.0),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Scrollbar(
              controller: _commentScrollController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _commentScrollController,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: Linkify(
                    text: showPositionMemo
                        ? node.joinedPositionMemo
                        : node.joinedKifComment,
                    style: TextStyle(
                      fontSize: settings.get<double>('fontSize'),
                    ),
                    strutStyle: StrutStyle(
                      fontSize: settings.get<double>('fontSize'),
                      height: 1.5,
                      forceStrutHeight: true,
                    ),
                    linkStyle: const TextStyle(
                      color: Colors.blue,
                      decoration: TextDecoration.none,
                    ),
                    onOpen: (link) async {
                      final url = Uri.parse(link.url);
                      if (await canLaunchUrl(url)) {
                        await launchUrl(
                          url,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        ShowErrorSnackbar.show(context, 'リンクを開けませんでした');
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
          if (showAdvanced)
            SizedBox(
              height: 20,
              child: Row(
                children: [
                  const Spacer(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _CommentFace.values
                        .map(
                          (face) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: _buildCommentFaceDot(face, hasPositionMemo),
                          ),
                        )
                        .toList(),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        showPositionMemo ? 'この局面のメモ' : '棋譜コメント',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    if (!showAdvanced) {
      return content;
    }

    return GestureDetector(
      onHorizontalDragStart: (_) => _commentSwipeDx = 0.0,
      onHorizontalDragUpdate: (details) => _commentSwipeDx += details.delta.dx,
      onHorizontalDragEnd: _handleCommentSwipeEnd,
      onHorizontalDragCancel: () => _commentSwipeDx = 0.0,
      child: content,
    );
  }

  Widget _buildCommentFaceDot(_CommentFace face, bool hasPositionMemo) {
    final isActive = face == _commentFace;
    final showRing = face == _CommentFace.positionMemo && hasPositionMemo;

    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: showRing ? Border.all(color: Colors.orange, width: 2) : null,
      ),
      child: Center(
        child: Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? Colors.grey[700] : Colors.grey[400],
          ),
        ),
      ),
    );
  }

  // 💡 文字なし仕様の大型ダイヤルウィジェット
  Widget _buildLargeOverlayDial() {
    return LargeOverlayDial(
      controlKey: _overlayDialKey,
      rotation: _dialRotation,
    );
  }

  Widget _buildControlPanel() {
    final bool showAdvanced = AppSettings().showAdvancedFeatures;
    return Container(
      color: const Color(0XFFF1F1F5),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        children: [
          // 0. 他棋譜ピル（現在の局面が他の棋譜にも出現する場合のみ表示）
          Expanded(
            flex: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: showAdvanced && _hasOtherKifAppearance
                  ? GestureDetector(
                      onTap: _openLeftSidebar,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.15),
                              blurRadius: 2,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final char in '他棋譜'.split(''))
                              Text(
                                char,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                  height: 1.1,
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(width: 24, height: 40),
            ),
          ),

          // 1. 最初の手へ移動ボタン
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.first_page),
                onPressed: () => setState(() => kifTree!.jumpTo(0)),
              ),
            ),
          ),

          // 2. 1手戻るボタン
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.chevron_left),
                iconSize: 36,
                onPressed: () => setState(() => kifTree!.stepBack()),
              ),
            ),
          ),

          // 3. 中央の手数表示枠（ドラッグでコメント欄に大型ダイヤル表示）
          Expanded(
            flex: 3,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 90),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!_isOverlayDialActive) {
                    _openRightSidebar();
                  }
                },
                onPanStart: (_) {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _isOverlayDialActive = true;
                  });
                },
                onPanUpdate: _processDialPanUpdate,
                onPanEnd: (_) {
                  setState(() {
                    _isOverlayDialActive = false;
                    _dialAccumulator = 0.0;
                  });
                },
                onPanCancel: () {
                  setState(() {
                    _isOverlayDialActive = false;
                    _dialAccumulator = 0.0;
                  });
                },
                child: Builder(
                  builder: (context) {
                    final int currentMove = kifTree!.currentNode.moveNumber;
                    final String moveLabel = kifTree!.currentNode.moveLabel?.replaceAll(RegExp(r'\(.*\)'), '') ?? '';

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.15),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${currentMove}手目',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.normal,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              moveLabel,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // 4. 1手進むボタン
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.chevron_right),
                iconSize: 36,
                onPressed: () => setState(() => kifTree!.stepNext()),
              ),
            ),
          ),

          // 5. 最後の手に移動ボタン
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.last_page),
                onPressed: () => setState(() => kifTree!.jumpTo(kifTree!.totalMoveCount)),
              ),
            ),
          ),

          // 6. メニュー（三点リーダー）
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: MenuAnchor(
                alignmentOffset: const Offset(0, 0),
                style: AppPopupMenuStyle.menuStyle,
                menuChildren: [
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.edit, size: 20),
                    child: const Text('棋譜を編集する'),
                    onPressed: () async {
                      final currentMove = kifTree?.currentNode.moveNumber ?? 0;

                      final List<int> branchPath = [];
                      GameNode? temp = kifTree?.currentNode;
                      while (temp != null && temp.parent != null) {
                        final parent = temp.parent!;
                        final index = parent.nextNodes.indexOf(temp);
                        if (index != -1) {
                          branchPath.insert(0, index);
                        }
                        temp = parent;
                      }

                      final updatedEntity = await Navigator.push<KifEntity>(
                        context,
                        MaterialPageRoute(
                          builder: (context) => KifEditorPage(
                            kifEntity: _currentKifEntity,
                            initialMoveNumber: currentMove,
                            initialBranchPath: branchPath,
                            isNewlyCreated: false,
                          ),
                        ),
                      );

                      if (mounted) {
                        setState(() {
                          _isLoading = true;
                          if (updatedEntity != null) {
                            _currentKifEntity = updatedEntity;
                          }
                        });
                        await _initKifData();

                        if (kifTree != null && branchPath.isNotEmpty) {
                          GameNode nodeTemp = kifTree!.root;
                          for (final idx in branchPath) {
                            if (idx >= 0 && idx < nodeTemp.nextNodes.length) {
                              nodeTemp.selectedBranchIndex = idx;
                              nodeTemp = nodeTemp.nextNodes[idx];
                            } else {
                              break;
                            }
                          }
                          kifTree!.currentNode = nodeTemp;
                        } else {
                          kifTree?.jumpTo(currentMove);
                        }
                      }
                    },
                  ),
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.share, size: 20),
                    child: const Text('棋譜ファイルを共有'),
                    onPressed: _shareKifData,
                  ),
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.collections, size: 20),
                    child: const Text('この局面でサムネイルを生成'),
                    onPressed: () => _handleMakeThumbnail(),
                  ),
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.copy, size: 20),
                    child: const Text('棋譜ファイルをコピー'),
                    onPressed: () {
                      // 保存・共有と同じ KifParser.encode の出力をコピーする
                      // （kifTree が無い＝棋譜ファイルが読めていない場合は従来通りエラー表示）
                      final rawContent = _rawKifContent;
                      final kifContent =
                          (kifTree == null || rawContent == null || rawContent.isEmpty)
                              ? null
                              : KifParser.encode(kifTree!);
                      if (kifContent == null || kifContent.isEmpty) {
                        ShowErrorSnackbar.show(context, 'コピーできる棋譜ファイルがありません');
                        return;
                      }
                      Clipboard.setData(ClipboardData(text: kifContent));
                      ShowSuccessSnackbar.show(context, '棋譜ファイルをコピーしました');
                    },
                  ),
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.account_tree, size: 20),
                    child: const Text('棋譜ツリーを表示'),
                    onPressed: _openRightSidebar,
                  ),
                  MenuItemButton(
                    style: AppPopupMenuStyle.itemStyle,
                    leadingIcon: const Icon(Icons.cached, size: 20),
                    child: const Text('盤面を反転'),
                    onPressed: () {
                      setState(() {
                        _isReversed = !_isReversed;
                      });
                    },
                  ),
                ],
                builder: (BuildContext context, MenuController controller, Widget? child) {
                  return IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_vert),
                    onPressed: () {
                      if (controller.isOpen) {
                        controller.close();
                      } else {
                        controller.open();
                      }
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerAndKomaDai({
    required String playerName,
    required bool isSente,
    required bool isUpper,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
      child: Row(
        children: [
          if (isSente) ...[
            Expanded(
              flex: 2,
              child: _buildPieceStand7Slots(isSente, isUpper),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 1,
              child: _buildNameLabel(playerName, isSente, Alignment.centerRight),
            ),
          ] else ...[
            Expanded(
              flex: 1,
              child: _buildNameLabel(playerName, isSente, Alignment.centerLeft),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: _buildPieceStand7Slots(isSente, isUpper),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPieceStand7Slots(bool isSente, bool isUpper) {
    final hand = isSente
        ? kifTree!.currentNode.state.senteHand
        : kifTree!.currentNode.state.goteHand;
    final assetPrefix = isUpper ? "w" : "b";

    const priorityOrder = ['fu', 'ya', 'ke', 'gi', 'ki', 'ka', 'hi'];

    final activeEntries = priorityOrder
        .where((key) => hand.containsKey(key) && (hand[key] ?? 0) > 0)
        .map((key) => MapEntry(key, hand[key]!))
        .toList();

    final List<MapEntry<String, int>?> slots = List.filled(7, null);

    if (isSente) {
      for (int i = 0; i < activeEntries.length; i++) {
        slots[i] = activeEntries[i];
      }
    } else {
      final reversedEntries = activeEntries.reversed.toList();
      for (int i = 0; i < reversedEntries.length; i++) {
        slots[6 - i] = reversedEntries[i];
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: slots.map((entry) {
        return Expanded(
          flex: 1,
          child: entry != null
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    final double size = constraints.maxWidth.clamp(16.0, 32.0);

                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Image.asset(
                            'assets/images/pieces/$assetPrefix${entry.key}.png',
                            width: size,
                            height: size,
                            fit: BoxFit.contain,
                          ),
                          if (entry.value > 1)
                            Positioned(
                              right: -1,
                              bottom: -1,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 0,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${entry.value}',
                                  style: TextStyle(
                                    fontSize: (size * 0.45).clamp(9.0, 12.0),
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                )
              : const SizedBox.shrink(),
        );
      }).toList(),
    );
  }

  Widget _buildNameLabel(String name, bool isSente, Alignment alignment) {
    return Align(
      alignment: alignment,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          "${isSente ? '▲' : '△'}$name",
          maxLines: 1,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
