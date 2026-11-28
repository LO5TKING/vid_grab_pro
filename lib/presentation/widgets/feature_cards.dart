import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class FeatureCardsSection extends StatelessWidget {
  const FeatureCardsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        // Heading
        const Text(
          'Why Choose VidGrab\nPro?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.6,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        // Subtitle
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            'The fastest and most reliable way to\ndownload your favorite content',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // 4 Feature Cards
        const _FeatureCard(
          icon: Icons.bolt_rounded,
          iconGradient: AppColors.lightningGradient,
          title: 'Lightning Fast',
          description:
              'Download videos and audio in seconds with our optimized servers',
        ),
        const SizedBox(height: 16),
        const _FeatureCard(
          icon: Icons.shield_outlined,
          iconGradient: AppColors.shieldGradient,
          title: 'Safe & Secure',
          description:
              'Your privacy matters. No data stored, completely anonymous',
        ),
        const SizedBox(height: 16),
        const _FeatureCard(
          icon: Icons.auto_awesome,
          iconGradient: AppColors.multiFormatGradient,
          title: 'Multiple Formats',
          description:
              'Support for MP3, MP4, and various quality options',
        ),
        const SizedBox(height: 16),
        const _FeatureCard(
          icon: Icons.file_download_outlined,
          iconGradient: AppColors.unlimitedGradient,
          title: 'Unlimited Downloads',
          description:
              'No limits, no registration. Download as much as you want',
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final List<Color> iconGradient;
  final String title;
  final String description;

  const _FeatureCard({
    required this.icon,
    required this.iconGradient,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rounded icon container
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: iconGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: iconGradient.first.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: 18),
          // Title
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          // Description
          Text(
            description,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
