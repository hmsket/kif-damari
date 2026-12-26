import 'package:flutter/material.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/dialogs/edit_kif_dialog.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/pages/kif_viewer_page.dart';
import 'package:kifdamari/widgets/circular_icon_background.dart';
import 'package:kifdamari/widgets/kif_item_widget.dart';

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
        child: Icon(Icons.edit, color: Colors.green),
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

/// ホームのグリッド表示用カード（ミニ盤 + 1行テキストのみ）
class KifGridItem extends StatelessWidget {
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

  Widget _buildBadge() {
    if (mode == AppMode.delete) {
      return Checkbox(
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        value: isSelected,
        onChanged: onChanged,
      );
    } else if (mode == AppMode.edit) {
      return const CircularIconBackground(
        child: Icon(Icons.edit, color: Colors.green),
      );
    }
    return const SizedBox.shrink();
  }

  static const TextStyle _titleStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.bold,
  );
  static const double _titlePaddingTop = 0;
  static const double _titlePaddingBottom = 4 * 1.3;

  double _measureTitleHeight(BuildContext context, String title) {
    final DefaultTextStyle defaultTextStyle = DefaultTextStyle.of(context);
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: title,
        style: defaultTextStyle.style.merge(_titleStyle),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textHeightBehavior: defaultTextStyle.textHeightBehavior,
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final double height = painter.height;
    painter.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final double titleHeight = _measureTitleHeight(context, kif.title);
    return Card(
      color: Color(kif.color!),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => _handleTap(context),
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;
                final double height = constraints.maxHeight;
                final double imageAreaHeight = height -
                    titleHeight -
                    _titlePaddingTop -
                    _titlePaddingBottom;
                final double imageSize = (width - 8) < (imageAreaHeight - 8)
                    ? width - 8
                    : imageAreaHeight - 8;

                double margin;
                double bottom;
                if (imageSize <= 0) {
                  margin = 4;
                  bottom = 4;
                } else {
                  margin = (width - imageSize) / 2;
                  bottom = imageAreaHeight - margin - imageSize;
                  if (bottom < 0) {
                    margin = width - imageAreaHeight;
                    bottom = 0;
                  }
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          margin,
                          margin,
                          margin,
                          bottom,
                        ),
                        child: Align(
                          alignment: Alignment.center,
                          child: KifItemWidget.buildKifuImage(kif.imgPath),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        margin,
                        _titlePaddingTop,
                        margin,
                        _titlePaddingBottom,
                      ),
                      child: Text(
                        kif.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.left,
                        style: _titleStyle,
                      ),
                    ),
                  ],
                );
              },
            ),
            if (mode == AppMode.delete)
              Positioned(
                top: 0,
                left: 0,
                child: _buildBadge(),
              ),
            if (mode == AppMode.edit)
              Positioned(
                top: 6,
                right: 6,
                child: _buildBadge(),
              ),
            if (mode == AppMode.normal && kif.isPendingSend)
              const Positioned(
                top: 6,
                right: 6,
                child: _PendingSendBadge(),
              ),
          ],
        ),
      ),
    );
  }
}
