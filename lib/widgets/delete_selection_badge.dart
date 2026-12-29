import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DeleteSelectionBadge extends StatelessWidget {
  static const double badgeWidth = 140;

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
  Widget build(BuildContext context) {
    final textStyle = useGoogleFonts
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

    return Material(
      color: Colors.red.shade600,
      elevation: 1,
      shadowColor: const Color(0x14000000),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: badgeWidth,
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Row(
            children: [
              const Icon(Icons.delete_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 0),
              Expanded(
                child: Text(
                  '$selectedCount件を削除する',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: textStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
