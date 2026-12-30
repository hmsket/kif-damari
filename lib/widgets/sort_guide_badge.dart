import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 並び替えモード中に表示する操作案内バッジ。
///
/// 形・表示位置は削除モードの件数バッジにそろえている。
class SortGuideBadge extends StatelessWidget {
  static const double badgeWidth = 228;
  static const String message = 'タブ・棋譜を長押しして移動';
  static final Color backgroundColor = Colors.yellow.shade50;

  final bool useGoogleFonts;

  const SortGuideBadge({
    super.key,
    this.useGoogleFonts = true,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = useGoogleFonts
        ? GoogleFonts.notoSansJp(
            color: Colors.brown.shade700,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          )
        : TextStyle(
            color: Colors.brown.shade700,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          );

    return Container(
      width: badgeWidth,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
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
          Icon(Icons.touch_app_outlined, color: Colors.brown.shade700, size: 20),
          const SizedBox(width: 16),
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
