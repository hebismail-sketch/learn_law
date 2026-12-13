import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';

class LegalBrowseHeaderTitle extends StatelessWidget {
  const LegalBrowseHeaderTitle({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
  });

  final String title;
  final String subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isLight = AppThemeController.isLight.value;
    final iconAccent = isLight
        ? AppColors.lightAccentColors[0]
        : const Color(0xFF8B5CF6);
    final iconColor = isLight
        ? AppColors.lightAccentColors[0]
        : const Color(0xFFB79AFF);

    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (icon case final icon?) ...[
          const SizedBox(width: 8),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconAccent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: iconAccent.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: iconAccent.withValues(alpha: isLight ? 0.08 : 0.18),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: 25),
          ),
        ],
      ],
    );
  }
}

class LegalBrowseBanner extends StatelessWidget {
  const LegalBrowseBanner({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final isLight = AppThemeController.isLight.value;

    return Container(
      height: 100,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color:
              (isLight
                      ? AppColors.lightAccentColors[0]
                      : const Color(0xFF7866DB))
                  .withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: isLight
                ? AppColors.lightPrimary.withValues(alpha: 0.12)
                : const Color(0x2E6554C8),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/mizan.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.high,
            errorBuilder: (context, error, stackTrace) => const ColoredBox(
              color: Color(0xFF111D3A),
              child: Center(
                child: Icon(
                  Icons.balance_rounded,
                  color: Color(0xFFE9B96E),
                  size: 48,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 12),
            child: Row(
              children: [
                Icon(
                  Icons.format_quote_rounded,
                  color: const Color(0xFFE9B96E),
                  size: 25,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFE3EAF5),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
