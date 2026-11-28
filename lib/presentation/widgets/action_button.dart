import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/download_format.dart';
import '../../data/models/platform_type.dart';
import '../../data/models/video_quality.dart';

class ActionButton extends StatelessWidget {
  final DownloadFormat format;
  final PlatformType platform;
  final VideoQuality quality;
  final bool isDownloading;
  final VoidCallback onPressed;

  const ActionButton({
    super.key,
    required this.format,
    required this.platform,
    required this.quality,
    required this.isDownloading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isVideo = format == DownloadFormat.video;
    final isYouTube = platform == PlatformType.youtube || platform == PlatformType.shorts;
    final buttonText = isVideo ? 'Download Video' : 'Download MP3';
    final subtitleText = isVideo
        ? (isYouTube ? quality.buttonLabel : 'Download ${platform.displayName} video in best quality')
        : 'Extract and download high-quality MP3 audio';

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isDownloading ? null : onPressed,
            borderRadius: BorderRadius.circular(18),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              width: double.infinity,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: AppColors.downloadBtnGradient,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.downloadBtnGradient[1].withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: isDownloading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        buttonText,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Subtitle under download button
        Text(
          subtitleText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
