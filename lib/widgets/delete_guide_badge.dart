import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/guide_badge.dart';

/// 削除モードで選択中の棋譜が0件のときに表示する操作案内バッジ。
class DeleteGuideBadge extends StatefulWidget {
  static const double badgeWidth = 188;
  static const String message = '削除したい棋譜を選択';
  static final Color backgroundColor = Colors.yellow.shade50;

  static const Duration bounceDuration = Duration(milliseconds: 360);

  final bool useGoogleFonts;

  const DeleteGuideBadge({
    super.key,
    this.useGoogleFonts = true,
  });

  @override
  State<DeleteGuideBadge> createState() => _DeleteGuideBadgeState();
}

class _DeleteGuideBadgeState extends State<DeleteGuideBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: DeleteGuideBadge.bounceDuration,
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.7, end: 1.12)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.12, end: 0.96)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.96, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
    ]).animate(_controller);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      alignment: Alignment.center,
      child: GuideBadge(
        message: DeleteGuideBadge.message,
        width: DeleteGuideBadge.badgeWidth,
        backgroundColor: DeleteGuideBadge.backgroundColor,
        foregroundColor: Colors.brown.shade700,
        icon: Icons.touch_app_outlined,
        padding: const EdgeInsets.fromLTRB(8, 10, 2, 10),
        useGoogleFonts: widget.useGoogleFonts,
      ),
    );
  }
}
