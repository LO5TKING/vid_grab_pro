import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/download_format.dart';
import '../../data/models/download_item.dart';
import '../../data/models/platform_type.dart';

class ActiveDownloadCard extends StatelessWidget {
  final DownloadTask task;
  final VoidCallback onCancel;
  final VoidCallback onOpenFile;
  final VoidCallback onDismiss;

  const ActiveDownloadCard({
    super.key,
    required this.task,
    required this.onCancel,
    required this.onOpenFile,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = task.status == DownloadStatus.completed;
    final isFailed = task.status == DownloadStatus.failed;
    final isCancelled = task.status == DownloadStatus.cancelled;
    final isFetching = task.status == DownloadStatus.fetchingInfo;
    final isDownloading = task.status == DownloadStatus.downloading;

    final progressPercent = Formatters.formatPercent(task.progress);
    final receivedFormatted = Formatters.formatBytes(task.receivedBytes);
    final totalFormatted = task.totalBytes > 0
        ? Formatters.formatBytes(task.totalBytes)
        : 'Unknown size';

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDone
              ? const Color(0xFF34C759).withValues(alpha: 0.5)
              : isFailed
                  ? Colors.redAccent.withValues(alpha: 0.5)
                  : AppColors.cardBorder,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isDone
                ? const Color(0xFF34C759).withValues(alpha: 0.15)
                : Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Platform & format badges + Status badge
          Row(
            children: [
              // Platform badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: task.platform.gradient),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(task.platform.icon, size: 12, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      task.platform.displayName,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Format & Quality badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.cardInnerTile,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardInnerTileBorder),
                ),
                child: Text(
                  task.format == DownloadFormat.mp3
                      ? 'MP3 Audio'
                      : (task.platform == PlatformType.youtube ||
                              task.platform == PlatformType.shorts)
                          ? 'MP4 ${task.quality?.title ?? '1080p'}'
                          : 'MP4 Video',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Status text / badge
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: isDone
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_rounded,
                                color: Color(0xFF34C759), size: 16),
                            SizedBox(width: 4),
                            Text(
                              'Ready',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF34C759),
                              ),
                            ),
                          ],
                        )
                      : isFailed
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.error_outline_rounded,
                                    color: Colors.redAccent, size: 16),
                                SizedBox(width: 4),
                                Text(
                                  'Failed',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ],
                            )
                          : isCancelled
                              ? const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.cancel_outlined,
                                        color: AppColors.textMuted, size: 16),
                                    SizedBox(width: 4),
                                    Text(
                                      'Cancelled',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                )
                              : isFetching
                                  ? const Text(
                                      'Fetching Stream...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.sparkleGold,
                                      ),
                                    )
                                  : Text(
                                      task.speed.isNotEmpty
                                          ? task.speed
                                          : 'Downloading...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Title & Thumbnail
          Row(
            children: [
              if (task.thumbnailUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    task.thumbnailUrl!,
                    width: 56,
                    height: 56,
                    cacheWidth: 168,
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _defaultMediaIcon(),
                  ),
                )
              else
                _defaultMediaIcon(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    if (task.author != null && task.author!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        task.author!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 8,
              child: isFetching
                  ? const LinearProgressIndicator(
                      backgroundColor: AppColors.cardInnerTile,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.sparkleGold,
                      ),
                    )
                  : LinearProgressIndicator(
                      value: isDone
                          ? 1.0
                          : (task.progress > 0.01 ? task.progress : null),
                      backgroundColor: AppColors.cardInnerTile,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDone
                            ? const Color(0xFF34C759)
                            : isFailed
                                ? Colors.redAccent
                                : isCancelled
                                    ? AppColors.textMuted
                                    : task.format == DownloadFormat.mp3
                                        ? AppColors.mp3Gradient.first
                                        : AppColors.videoGradient.first,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),

          // Details row: Percentage, bytes, and action button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isFetching
                    ? 'Connecting to servers...'
                    : (task.totalBytes > 0
                        ? '$receivedFormatted / $totalFormatted'
                        : '$receivedFormatted downloaded'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                isFetching ? '' : (isDone ? '100%' : progressPercent),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action row
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isDownloading || isFetching)
                TextButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded,
                      size: 16, color: Colors.redAccent),
                  label: const Text(
                    'Cancel Download',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              if (isDone) ...[
                TextButton.icon(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.check, size: 16, color: AppColors.textSecondary),
                  label: const Text(
                    'Dismiss',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: onOpenFile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF34C759),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 16),
                  label: const Text(
                    'Open File',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              if (isFailed || isCancelled)
                TextButton(
                  onPressed: onDismiss,
                  child: const Text(
                    'Dismiss',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _defaultMediaIcon() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: AppColors.cardInnerTile,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardInnerTileBorder),
      ),
      child: Icon(
        task.format == DownloadFormat.mp3
            ? Icons.music_note_rounded
            : Icons.play_arrow_rounded,
        color: AppColors.textSecondary,
        size: 28,
      ),
    );
  }
}
