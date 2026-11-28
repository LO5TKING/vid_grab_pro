import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/download_format.dart';

class FormatSelector extends StatelessWidget {
  final DownloadFormat selectedFormat;
  final ValueChanged<DownloadFormat> onFormatChanged;

  const FormatSelector({
    super.key,
    required this.selectedFormat,
    required this.onFormatChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Video Button
        Expanded(
          child: _FormatButton(
            title: 'Video',
            subtitle: null,
            icon: Icons.videocam_outlined,
            isSelected: selectedFormat == DownloadFormat.video,
            activeGradient: AppColors.videoGradient,
            onTap: () => onFormatChanged(DownloadFormat.video),
          ),
        ),
        const SizedBox(width: 14),
        // MP3 Audio Button
        Expanded(
          child: _FormatButton(
            title: 'MP3',
            subtitle: 'Audio',
            icon: Icons.music_note_outlined,
            isSelected: selectedFormat == DownloadFormat.mp3,
            activeGradient: AppColors.mp3Gradient,
            onTap: () => onFormatChanged(DownloadFormat.mp3),
          ),
        ),
      ],
    );
  }
}

class _FormatButton extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final bool isSelected;
  final List<Color> activeGradient;
  final VoidCallback onTap;

  const _FormatButton({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.activeGradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: activeGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.3)
                  : AppColors.cardInnerTileBorder,
              width: 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeGradient.first.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : AppColors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 10),
              if (subtitle != null)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                        letterSpacing: -0.2,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                        letterSpacing: -0.2,
                        height: 1.1,
                      ),
                    ),
                  ],
                )
              else
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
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
