import 'dart:math' as math;

import 'package:flutter/material.dart';

/// ホームの盤タイル表示で共通して使う配色・余白・グリッド計算。
class KifTileStyle {
  static const Color background = Color(0xFFFFFFFF);
  static const Color contentBackground = Color(0xFFF5F5F7);
  static const Color selectedTabBackground = Color(0xFF333333);
  static const Color primaryText = Color(0xFF1D1D1F);
  static const Color secondaryText = Color(0xFF6E6E73);
  static const Color appleBlue = Color(0xFF0071E3);
  static const Color fill = Color(0xFFF0F0F2);
  static const Color cardBorder = Color(0xFFD2D2D7);
  static const Color selectionCircleBorder = Color(0xFF8E8E93);

  static const EdgeInsets gridPadding = EdgeInsets.all(16);
  static const double gridCrossAxisSpacing = 10;
  static const double gridMainAxisSpacing = 16;
  static const double gridMaxCrossAxisExtent = 200;
  static const double tabletBreakpoint = 600;
  static const double _gridAutoStep =
      gridMaxCrossAxisExtent + gridCrossAxisSpacing;

  /// 縦向きのスマホは2列。横向き・タブレットは現行の自動列数。
  static int gridCrossAxisCount(BuildContext context, double contentWidth) {
    final size = MediaQuery.sizeOf(context);
    final isPhonePortrait =
        size.height >= size.width && size.shortestSide < tabletBreakpoint;
    if (isPhonePortrait) return 2;
    return math.max(1, (contentWidth / _gridAutoStep).ceil());
  }

  static double gridTileWidth(int crossAxisCount, double contentWidth) {
    final usableWidth =
        contentWidth - gridCrossAxisSpacing * (crossAxisCount - 1);
    return usableWidth / crossAxisCount;
  }

  static SliverGridDelegateWithFixedCrossAxisCount gridDelegate(
    BuildContext context,
    double contentWidth, {
    required double textAreaHeight,
  }) {
    final count = gridCrossAxisCount(context, contentWidth);
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: count,
      crossAxisSpacing: gridCrossAxisSpacing,
      mainAxisSpacing: gridMainAxisSpacing,
      mainAxisExtent:
          gridTileWidth(count, contentWidth) + textAreaHeight,
    );
  }
}
