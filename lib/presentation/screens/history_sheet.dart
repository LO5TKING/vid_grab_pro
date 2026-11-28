import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/download_format.dart';
import '../../data/models/download_item.dart';
import '../../logic/cubits/vidgrab/vidgrab_cubit.dart';
import '../../logic/cubits/vidgrab/vidgrab_state.dart';

class HistorySheet extends StatelessWidget {
  const HistorySheet({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VidGrabCubit, VidGrabState>(
      builder: (context, state) {
        final history = state.history;

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF141336),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 18),

              // Title row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        color: AppColors.sparkleGold,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Downloads (${history.length})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  if (history.isNotEmpty)
                    TextButton(
                      onPressed: () => context.read<VidGrabCubit>().clearHistory(),
                      child: const Text(
                        'Clear All',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // List of downloaded items
              if (history.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.file_download_off_rounded,
                        size: 48,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No downloads yet',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Your downloaded videos and audios will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, i) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = history[index];
                      return _HistoryItemTile(task: item);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryItemTile extends StatelessWidget {
  final DownloadTask task;

  const _HistoryItemTile({required this.task});

  @override
  Widget build(BuildContext context) {
    final sizeFormatted = Formatters.formatBytes(task.totalBytes > 0 ? task.totalBytes : task.receivedBytes);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardInnerTile,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardInnerTileBorder),
      ),
      child: Row(
        children: [
          // Icon badge
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: task.platform.gradient),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: task.format == DownloadFormat.mp3
                  ? const Icon(
                      Icons.music_note_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : FaIcon(
                      task.platform.icon,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${task.format == DownloadFormat.mp3 ? "MP3" : "MP4 (${task.quality?.title ?? '1080p'})"} • $sizeFormatted',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Open button
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
            tooltip: 'Open',
            onPressed: () => context.read<VidGrabCubit>().openFile(task),
          ),
        ],
      ),
    );
  }
}
