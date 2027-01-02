import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/guide_badge.dart';

/// 削除モードで選択中の棋譜が0件のときに表示する操作案内バッジ。
class DeleteGuideBadge extends StatelessWidget {
  static const double badgeWidth = 188;
  static const String message = '削除したい棋譜を選択';
  static final Color backgroundColor = Colors.yellow.shade50;

  final bool useGoogleFonts;

  const DeleteGuideBadge({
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
      padding: const EdgeInsets.fromLTRB(8, 10, 2, 10),
      useGoogleFonts: useGoogleFonts,
    );
  }
}
