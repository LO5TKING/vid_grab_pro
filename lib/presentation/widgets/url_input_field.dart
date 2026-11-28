import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/platform_type.dart';

class UrlInputField extends StatelessWidget {
  final TextEditingController controller;
  final PlatformType platform;
  final ValueChanged<String> onChanged;
  final VoidCallback onPaste;
  final VoidCallback onClear;
  final VoidCallback onLoadSample;

  const UrlInputField({
    super.key,
    required this.controller,
    required this.platform,
    required this.onChanged,
    required this.onPaste,
    required this.onClear,
    required this.onLoadSample,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Paste URL',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            // Sample test link button
            InkWell(
              onTap: onLoadSample,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      size: 13,
                      color: AppColors.sparkleGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Sample URL',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.cardInnerTileBorder,
              width: 1.2,
            ),
          ),
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: platform.inputPlaceholder,
              hintStyle: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: const Icon(
                Icons.link,
                color: AppColors.textMuted,
                size: 22,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      if (value.text.isEmpty) return const SizedBox.shrink();
                      return IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        color: AppColors.textSecondary,
                        tooltip: 'Clear',
                        onPressed: onClear,
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.content_paste_rounded, size: 19),
                    color: AppColors.textSecondary,
                    tooltip: 'Paste from clipboard',
                    onPressed: onPaste,
                  ),
                ],
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
