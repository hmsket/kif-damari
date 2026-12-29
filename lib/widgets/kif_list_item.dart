import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/dialogs/edit_kif_dialog.dart';
import 'package:kifdamari/logic/diagram_generator.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/pages/kif_viewer_page.dart';
import 'package:kifdamari/widgets/circular_icon_background.dart';
import 'package:kifdamari/widgets/kif_item_widget.dart';
import 'package:kifdamari/widgets/kif_tile_style.dart';

class KifListItem extends StatelessWidget {
  final KifEntity kif;
  final AppMode mode;
  final VoidCallback onRefresh;
  final int? index;

  final bool isSelected;
  final ValueChanged<bool?>? onChanged;

  /// 通常モードでカードをタップしたときの処理を差し替える。
  final VoidCallback? onTap;

  const KifListItem({
    super.key,
    required this.kif,
    required this.mode,
    required this.onRefresh,
    this.index,
    this.isSelected = false,
    this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget? trailingWidget;
    if (mode == AppMode.edit) {
      trailingWidget = const CircularIconBackground(
        child: Icon(Icons.edit_outlined, color: Colors.green),
      );
    } else if (mode == AppMode.normal && kif.isPendingSend) {
      trailingWidget = _buildPendingBadge();
    }

    return Card(
      color: Color(kif.color!),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: InkWell(
        onTap: () {
          if (mode == AppMode.delete) {
            if (onChanged != null) {
              onChanged!(!isSelected);
            }
          } else if (mode == AppMode.edit) {
            showEditKifDialog(context, kif, onRefresh);
          } else if (mode == AppMode.normal) {
            final tap = onTap;
            if (tap != null) {
              tap();
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => KifViewerPage(kifEntity: kif),
              ),
            ).then((_) => onRefresh());
          }
        },
        child: Row(
          children: [
            if (mode == AppMode.delete)
              Padding(
                padding: const EdgeInsets.only(left: 10.0),
                child: SizedBox(
                  width: 10,
                  child: Checkbox(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    value: isSelected,
                    onChanged: onChanged,
                  ),
                ),
              ),
            Expanded(
              child: KifItemWidget(
                title: kif.title,
                detail: kif.detail,
                imgPath: kif.imgPath,
                trailing: trailingWidget,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 送信待ち（オフラインで退避保存中）の棋譜であることを示す印
  Widget _buildPendingBadge() {
    return const _PendingSendBadge();
  }
}

/// 送信待ち（オフラインで退避保存中）の棋譜であることを示す印
class _PendingSendBadge extends StatelessWidget {
  const _PendingSendBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.orange,
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        '送信待ち',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// ホームのグリッド表示用の盤タイル（盤サムネイル + タイトル + 詳細1行）
class KifGridItem extends StatelessWidget {
  /// 盤の下のテキスト領域（上10 + タイトル18 + 間隔4 + 詳細15 + 下12）。
  static const double textAreaHeight = 59.0;
  static const double _cardRadius = 10.0;

  final KifEntity kif;
  final AppMode mode;
  final VoidCallback onRefresh;

  final bool isSelected;
  final ValueChanged<bool?>? onChanged;
  final VoidCallback? onTap;

  const KifGridItem({
    super.key,
    required this.kif,
    required this.mode,
    required this.onRefresh,
    this.isSelected = false,
    this.onChanged,
    this.onTap,
  });

  void _handleTap(BuildContext context) {
    final tap = onTap;
    if (tap != null) {
      tap();
      return;
    }
    if (mode == AppMode.delete) {
      onChanged?.call(!isSelected);
    } else if (mode == AppMode.edit) {
      showEditKifDialog(context, kif, onRefresh);
    } else if (mode == AppMode.normal) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => KifViewerPage(kifEntity: kif),
        ),
      ).then((_) => onRefresh());
    }
  }

  /// 詳細の先頭1行だけをタイルに表示する。
  String get _detailFirstLine {
    final detail = kif.detail ?? '';
    if (detail.isEmpty) return '';
    return detail.split(RegExp(r'\r?\n')).first;
  }

  Widget _buildBoardImage() {
    Widget image;
    final imgPath = kif.imgPath;
    if (imgPath != null && imgPath.isNotEmpty) {
      final file = File(imgPath);
      if (file.existsSync()) {
        image = Image.file(file, fit: BoxFit.cover);
      } else {
        image = Image.asset('assets/images/initial.png', fit: BoxFit.cover);
      }
    } else {
      image = Image.asset('assets/images/initial.png', fit: BoxFit.cover);
    }

    // サムネイル画像の余白（盤枠の外側）を切り落とし、盤の外枠線が
    // タイルの左右端に来るようにする。外枠線の外側まで含めて切り出す
    // ことで、下のキャプション枠の左右線が盤の左右の線と一致する。
    final double boardWithStroke =
        DiagramGenerator.boardSize + DiagramGenerator.boardOuterStrokeWidth;
    return ClipRect(
      child: Transform.scale(
        scale: DiagramGenerator.totalSize / boardWithStroke,
        child: image,
      ),
    );
  }

  /// 盤タイルの幅 [boardSize] で表示したときの盤外枠線の太さ。
  static double boardLineWidthFor(double boardSize) {
    final double boardWithStroke =
        DiagramGenerator.boardSize + DiagramGenerator.boardOuterStrokeWidth;
    return DiagramGenerator.boardOuterStrokeWidth *
        boardSize /
        boardWithStroke;
  }

  Widget _buildSelectionCircle(bool selected) {
    return Container(
      key: ValueKey('kif_select_${kif.id}'),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? KifTileStyle.appleBlue
            : const Color(0xB3FFFFFF),
        border: Border.all(
          color: selected
              ? KifTileStyle.appleBlue
              : KifTileStyle.selectionCircleBorder,
          width: 1.5,
        ),
      ),
      child: selected
          ? const Icon(Icons.check, color: Colors.white, size: 18)
          : null,
    );
  }

  Widget _buildBoard() {
    final isDelete = mode == AppMode.delete;
    final selected = isDelete && isSelected;

    return Stack(
      fit: StackFit.expand,
      children: [
        SizedBox.expand(
          key: ValueKey('board_${kif.id}'),
          child: _buildBoardImage(),
        ),
        if (isDelete)
          Positioned(
            top: 8,
            left: 8,
            child: _buildSelectionCircle(selected),
          ),
        if (mode == AppMode.edit)
          const Positioned(
            top: 6,
            right: 6,
            child: CircularIconBackground(
              child: Icon(Icons.edit_outlined, color: Colors.green),
            ),
          ),
        if (mode == AppMode.normal && kif.isPendingSend)
          const Positioned(
            top: 6,
            right: 6,
            child: _PendingSendBadge(),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 0;
        final double maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : double.infinity;
        double boardSize = maxWidth;
        if (maxHeight.isFinite) {
          boardSize = math.min(maxWidth, math.max(0, maxHeight - textAreaHeight));
        }
        final bool selected = mode == AppMode.delete && isSelected;
        final double boardLineWidth = boardLineWidthFor(boardSize);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _handleTap(context),
          child: Container(
            key: ValueKey('kif_card_${kif.id}'),
            decoration: BoxDecoration(
              color: KifTileStyle.background,
              // 上は角丸にせず、キャプション側の下角だけ丸める。
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(_cardRadius),
              ),
            ),
            // 選択中だけカード全体に青い太枠を描く（通常時は盤の下だけ）。
            foregroundDecoration: selected
                ? BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(_cardRadius),
                    ),
                    border: Border.all(
                      color: KifTileStyle.appleBlue,
                      width: 3.0,
                    ),
                  )
                : null,
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: boardSize,
                  height: boardSize,
                  child: _buildBoard(),
                ),
                // 盤の直下に、盤の左右端とつながる枠を描く。
                // 上辺は盤の下辺に接しているため描かない。
                Container(
                  key: ValueKey('kif_caption_${kif.id}'),
                  color: Color(kif.color ?? 0xFFFFFFFF),
                  foregroundDecoration: selected
                      ? null
                      : BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(_cardRadius),
                          ),
                          border: Border(
                            left: BorderSide(
                              color: KifTileStyle.cardBorder,
                              width: boardLineWidth,
                            ),
                            right: BorderSide(
                              color: KifTileStyle.cardBorder,
                              width: boardLineWidth,
                            ),
                            bottom: BorderSide(
                              color: KifTileStyle.cardBorder,
                              width: boardLineWidth,
                            ),
                          ),
                        ),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 18,
                        child: Text(
                          kif.title.isEmpty ? '' : kif.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            fontWeight: FontWeight.bold,
                            color: KifTileStyle.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 15,
                        child: Text(
                          _detailFirstLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontSize: 11,
                            height: 1.25,
                            color: KifTileStyle.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
