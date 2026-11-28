import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class HeaderWidget extends StatelessWidget {
  const HeaderWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top Icon: Gold sparkle + White download tray icon
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.auto_awesome,
              color: AppColors.sparkleGold,
              size: 26,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(2),
              child: const Icon(
                Icons.file_download_outlined,
                color: Colors.white,
                size: 28,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Title: VidGrab Pro
        const Text(
          'VidGrab Pro',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 10),
        // Subtitle
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            'Download videos & audio from YouTube,\nInstagram, Facebook, and YouTube Shorts\nwith ease',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.35,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
