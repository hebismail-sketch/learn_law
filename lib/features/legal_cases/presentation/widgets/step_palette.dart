import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

/// A step's colour identity, shared by roadmap steps and the lists that lead
/// into the roadmap.
class StepAccent {
  final Color color;
  final Color glow;
  final Color badgeBg;
  final Color badgeText;
  final IconData icon;

  const StepAccent({
    required this.color,
    required this.glow,
    required this.badgeBg,
    required this.badgeText,
    required this.icon,
  });
}

abstract final class StepPalette {
  static const List<IconData> _icons = [
    Icons.assignment_turned_in_rounded,
    Icons.account_balance_rounded,
    Icons.gavel_rounded,
    Icons.find_in_page_rounded,
    Icons.auto_stories_rounded,
  ];

  static const StepAccent fallback = StepAccent(
    color: Color(0xFF5C80A7),
    glow: Color(0xFF466888),
    badgeBg: Color(0xFF202C40),
    badgeText: Color(0xFF91AAC5),
    icon: Icons.assignment_rounded,
  );

  static StepAccent of(int stepNumber, {bool isLight = false}) {
    final index = (stepNumber - 1) % _icons.length;
    final icon = _icons[index];

    if (isLight) {
      final color = AppColors
          .lightAccentColors[index % AppColors.lightAccentColors.length];
      final deepColor = Color.lerp(color, const Color(0xFF14263D), 0.3)!;
      return StepAccent(
        color: color,
        glow: deepColor,
        badgeBg: Color.alphaBlend(
          color.withValues(alpha: 0.14),
          AppColors.lightSurface,
        ),
        badgeText: deepColor,
        icon: icon,
      );
    }

    final color =
        AppColors.darkFolderAccents[index % AppColors.darkFolderAccents.length];
    return StepAccent(
      color: color,
      glow: Color.lerp(color, AppColors.darkBackground, 0.22)!,
      badgeBg: Color.alphaBlend(
        color.withValues(alpha: 0.17),
        AppColors.darkSurface,
      ),
      badgeText: Color.lerp(color, Colors.white, 0.34)!,
      icon: icon,
    );
  }
}
