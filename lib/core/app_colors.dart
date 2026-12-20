import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryLight = Color(0xFFEEF2FF);
  static const Color primaryDark = Color(0xFF3730A3);

  static const Color background = Color(0xFFF4F6FA);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE2E8F0);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color danger = Color(0xFFDC2626);
}

class BizMapLogo extends StatelessWidget {
  final double size;
  final Color? textColor;

  const BizMapLogo({
    super.key,
    this.size = 28,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final badgeDiameter = size + 10;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: badgeDiameter,
          height: badgeDiameter,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.16),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/image/logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                Icons.location_on_rounded,
                color: AppColors.primary,
                size: size * 0.72,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'BizMap',
          style: TextStyle(
            fontSize: size * 0.85,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: textColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}