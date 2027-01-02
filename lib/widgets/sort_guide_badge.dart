import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/guide_badge.dart';

/// 並び替えモード中に表示する操作案内バッジ。
///
/// 形・表示位置は削除モードの件数バッジにそろえている。
class SortGuideBadge extends StatelessWidget {
  static const double badgeWidth = 212;
  static const String message = 'タブ・棋譜を長押しして移動';
  static final Color backgroundColor = Colors.yellow.shade50;

  final bool useGoogleFonts;

  const SortGuideBadge({
    super.key,
    this.useGoogleFonts = true,
  });

  @override
  Widget build(BuildContext context) {
    return GuideBadge(
      message: message,
      width: badgeWidth,
      backgroundColor: backgroundColor,
      foregroundColor: Colors.brown.shade700,
      icon: Icons.touch_app_outlined,
      useGoogleFonts: useGoogleFonts,
    );
  }
}
