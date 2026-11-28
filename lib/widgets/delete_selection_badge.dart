import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DeleteSelectionBadge extends StatelessWidget {
  static const double badgeWidth = 168;

  final int selectedCount;
  final bool useGoogleFonts;

  const DeleteSelectionBadge({
    super.key,
    required this.selectedCount,
    this.useGoogleFonts = true,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = useGoogleFonts
        ? GoogleFonts.notoSansJp(
            color: Colors.red.shade800,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          )
        : TextStyle(
            color: Colors.red.shade800,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          );

    return Container(
      width: badgeWidth,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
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
          const Icon(Icons.info_outline, color: Colors.red, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$selectedCount件選択中',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: textStyle,
            ),
          ),
        ],
      ),
    );
  }
}
