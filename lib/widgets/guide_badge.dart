import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// モード中の操作案内を表示する淡い黄色のバッジ。
class GuideBadge extends StatelessWidget {
  final String message;
  final double width;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;
  final EdgeInsets padding;
  final bool useGoogleFonts;

  const GuideBadge({
    super.key,
    required this.message,
    required this.width,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.icon,
    this.padding = const EdgeInsets.fromLTRB(8, 10, 12, 10),
    this.useGoogleFonts = true,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = useGoogleFonts
        ? GoogleFonts.notoSansJp(
            color: foregroundColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          )
        : TextStyle(
            color: foregroundColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          );

    return Container(
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: foregroundColor, size: 20),
          const SizedBox(width: 4),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                message,
                maxLines: 1,
                softWrap: false,
                style: textStyle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
