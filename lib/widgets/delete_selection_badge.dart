import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DeleteSelectionBadge extends StatefulWidget {
  static const double badgeWidth = 140;
  static const Duration bounceDuration = Duration(milliseconds: 360);

  final int selectedCount;
  final bool useGoogleFonts;
  final VoidCallback? onTap;

  const DeleteSelectionBadge({
    super.key,
    required this.selectedCount,
    this.useGoogleFonts = true,
    this.onTap,
  });

  @override
  State<DeleteSelectionBadge> createState() => _DeleteSelectionBadgeState();
}

class _DeleteSelectionBadgeState extends State<DeleteSelectionBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: DeleteSelectionBadge.bounceDuration,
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
    final textStyle = widget.useGoogleFonts
        ? GoogleFonts.notoSansJp(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          )
        : const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          );

    return ScaleTransition(
      scale: _scale,
      alignment: Alignment.center,
      child: Material(
        color: Colors.red.shade600,
        elevation: 1,
        shadowColor: const Color(0x14000000),
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Container(
            width: DeleteSelectionBadge.badgeWidth,
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
            child: Row(
              children: [
                const Icon(Icons.delete_outlined, color: Colors.white, size: 20),
                const SizedBox(width: 0),
                Expanded(
                  child: Text(
                    '${widget.selectedCount}件を削除する',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: textStyle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
