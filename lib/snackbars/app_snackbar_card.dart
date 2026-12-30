import 'package:flutter/material.dart';

/// 成功・エラーのスナックバーで共通のフローティングカード。
class AppSnackBarCard extends StatelessWidget {
  static const Color backgroundColor = Color(0xFFFFFCF2);
  static const Color textColor = Color(0xFF1D1D1F);
  static const Color successIconColor = Color(0xFF2E9B4F);
  static const Color errorIconColor = Color(0xFFD32F2F);
  static const double borderRadius = 32.0;

  final IconData icon;
  final Color iconColor;
  final String message;

  const AppSnackBarCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.sizeOf(context).width - 48.0;
    return Container(
      key: const ValueKey('app_snackbar_card'),
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textColor,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
