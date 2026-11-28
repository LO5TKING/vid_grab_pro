import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/platform_type.dart';

class PlatformGrid extends StatelessWidget {
  final PlatformType selectedPlatform;
  final ValueChanged<PlatformType> onPlatformSelected;

  const PlatformGrid({
    super.key,
    required this.selectedPlatform,
    required this.onPlatformSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Platform',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 12),
        // 2x2 Grid
        Row(
          children: [
            Expanded(
              child: _PlatformTile(
                platform: PlatformType.youtube,
                isSelected: selectedPlatform == PlatformType.youtube,
                onTap: () => onPlatformSelected(PlatformType.youtube),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _PlatformTile(
                platform: PlatformType.shorts,
                isSelected: selectedPlatform == PlatformType.shorts,
                onTap: () => onPlatformSelected(PlatformType.shorts),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _PlatformTile(
                platform: PlatformType.instagram,
                isSelected: selectedPlatform == PlatformType.instagram,
                onTap: () => onPlatformSelected(PlatformType.instagram),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _PlatformTile(
                platform: PlatformType.facebook,
                isSelected: selectedPlatform == PlatformType.facebook,
                onTap: () => onPlatformSelected(PlatformType.facebook),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PlatformTile extends StatelessWidget {
  final PlatformType platform;
  final bool isSelected;
  final VoidCallback onTap;

  const _PlatformTile({
    required this.platform,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = platform.gradient;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.35)
                  : AppColors.cardInnerTileBorder,
              width: 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: gradient.first.withValues(alpha: 0.4),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(
                platform.icon,
                color: isSelected ? Colors.white : AppColors.textSecondary,
                size: 24,
              ),
              const SizedBox(height: 10),
              Text(
                platform.displayName,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
