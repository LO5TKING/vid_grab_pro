import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/video_quality.dart';

class QualitySelector extends StatelessWidget {
  final List<VideoQuality> availableQualities;
  final VideoQuality selectedQuality;
  final bool isInspecting;
  final VideoQuality? maxQuality;
  final ValueChanged<VideoQuality> onQualitySelected;

  const QualitySelector({
    super.key,
    required this.availableQualities,
    required this.selectedQuality,
    this.isInspecting = false,
    this.maxQuality,
    required this.onQualitySelected,
  });

  @override
  Widget build(BuildContext context) {
    // If availableQualities is empty, fallback to defaultQualities
    final qualities = availableQualities.isNotEmpty
        ? availableQualities
        : VideoQuality.defaultQualities;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Select Quality',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            if (isInspecting)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.sparkleGold),
                    ),
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Detecting qualities...',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.sparkleGold,
                    ),
                  ),
                ],
              )
            else if (maxQuality != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.cardInnerTile,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.cardInnerTileBorder),
                ),
                child: Text(
                  'Max: ${maxQuality!.title}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Dynamic Quality Layout based on available qualities count
        if (qualities.length == 1) ...[
          // Single quality available (e.g. only 480p)
          _QualityTile(
            quality: qualities.first,
            isSelected: selectedQuality == qualities.first,
            onTap: () => onQualitySelected(qualities.first),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  'This video is only available in ${qualities.first.title}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ] else if (qualities.length == 2) ...[
          // Two qualities available (e.g. 720p, 480p)
          Row(
            children: [
              Expanded(
                child: _QualityTile(
                  quality: qualities[0],
                  isSelected: selectedQuality == qualities[0],
                  onTap: () => onQualitySelected(qualities[0]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QualityTile(
                  quality: qualities[1],
                  isSelected: selectedQuality == qualities[1],
                  onTap: () => onQualitySelected(qualities[1]),
                ),
              ),
            ],
          ),
        ] else if (qualities.length == 3) ...[
          // Three qualities available (e.g. 1080p, 720p, 480p)
          Row(
            children: [
              Expanded(
                child: _QualityTile(
                  quality: qualities[0],
                  isSelected: selectedQuality == qualities[0],
                  onTap: () => onQualitySelected(qualities[0]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QualityTile(
                  quality: qualities[1],
                  isSelected: selectedQuality == qualities[1],
                  onTap: () => onQualitySelected(qualities[1]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QualityTile(
                  quality: qualities[2],
                  isSelected: selectedQuality == qualities[2],
                  onTap: () => onQualitySelected(qualities[2]),
                ),
              ),
              const SizedBox(width: 12),
              const Spacer(),
            ],
          ),
        ] else ...[
          // 4 or more qualities (4K, 1080p, 720p, 480p)
          Row(
            children: [
              Expanded(
                child: _QualityTile(
                  quality: qualities[0],
                  isSelected: selectedQuality == qualities[0],
                  onTap: () => onQualitySelected(qualities[0]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QualityTile(
                  quality: qualities[1],
                  isSelected: selectedQuality == qualities[1],
                  onTap: () => onQualitySelected(qualities[1]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QualityTile(
                  quality: qualities[2],
                  isSelected: selectedQuality == qualities[2],
                  onTap: () => onQualitySelected(qualities[2]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QualityTile(
                  quality: qualities[3],
                  isSelected: selectedQuality == qualities[3],
                  onTap: () => onQualitySelected(qualities[3]),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _QualityTile extends StatelessWidget {
  final VideoQuality quality;
  final bool isSelected;
  final VoidCallback onTap;

  const _QualityTile({
    required this.quality,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: AppColors.qualityGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? AppColors.qualityActiveBorder
                  : AppColors.cardInnerTileBorder,
              width: isSelected ? 1.5 : 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.qualityGradient.first
                          .withValues(alpha: 0.45),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    quality.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : AppColors.textSecondary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (quality.hasSparkle) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.auto_awesome,
                      size: 14,
                      color: AppColors.sparkleGold,
                    ),
                  ],
                ],
              ),
              if (quality.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  quality.subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.9)
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
