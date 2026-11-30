import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/download_format.dart';
import '../../data/models/download_item.dart';
import '../../data/models/platform_type.dart';
import '../../data/models/video_quality.dart';
import '../../data/services/media_extractor_service.dart';
import '../../logic/cubits/vidgrab/vidgrab_cubit.dart';
import '../../logic/cubits/vidgrab/vidgrab_state.dart';
import '../widgets/action_button.dart';
import '../widgets/active_download_card.dart';
import '../widgets/feature_cards.dart';
import '../widgets/footer_section.dart';
import '../widgets/format_selector.dart';
import '../widgets/header_widget.dart';
import '../widgets/platform_grid.dart';
import '../widgets/quality_selector.dart';
import '../widgets/url_input_field.dart';
import 'history_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _urlController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _showHistorySheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: context.read<VidGrabCubit>(),
        child: const HistorySheet(),
      ),
    );
  }

  void _showSnackBar(BuildContext context, String message, Color backgroundColor) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VidGrabCubit>();

    return BlocListener<VidGrabCubit, VidGrabState>(
      listenWhen: (prev, curr) =>
          (curr.errorMessage != null && prev.errorMessage != curr.errorMessage) ||
          (curr.infoMessage != null && prev.infoMessage != curr.infoMessage) ||
          (prev.currentTask?.id != curr.currentTask?.id &&
              curr.currentTask != null &&
              curr.currentTask!.status.isActive) ||
          prev.url != curr.url,
      listener: (context, state) {
        if (_urlController.text != state.url) {
          _urlController.value = TextEditingValue(
            text: state.url,
            selection: TextSelection.collapsed(offset: state.url.length),
          );
        }

        if (state.currentTask != null &&
            state.currentTask!.status.isActive &&
            _scrollController.hasClients &&
            _scrollController.offset > 0) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        }

        if (state.errorMessage != null) {
          _showSnackBar(context, state.errorMessage!, Colors.redAccent);
        } else if (state.infoMessage != null) {
          _showSnackBar(context, state.infoMessage!, const Color(0xFF1B204D));
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bgBottom,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.bgTop,
                AppColors.bgMid,
                AppColors.bgBottom,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.list(
                        children: [
                          const SizedBox(height: 24),
                          const RepaintBoundary(child: HeaderWidget()),
                          const SizedBox(height: 28),

                          // Active Download Progress Card
                          BlocSelector<VidGrabCubit, VidGrabState, DownloadTask?>(
                            selector: (state) => state.currentTask,
                            builder: (context, currentTask) {
                              if (currentTask == null) {
                                return const SizedBox.shrink();
                              }
                              return RepaintBoundary(
                                child: ActiveDownloadCard(
                                  task: currentTask,
                                  onCancel: cubit.cancelDownload,
                                  onOpenFile: () => cubit.openFile(currentTask),
                                  onDismiss: cubit.dismissCurrentTask,
                                ),
                              );
                            },
                          ),

                          // Main Action Card
                          RepaintBoundary(
                            child: _MainActionCard(
                              urlController: _urlController,
                              cubit: cubit,
                            ),
                          ),

                          const SizedBox(height: 36),
                          const RepaintBoundary(child: FeatureCardsSection()),
                          const SizedBox(height: 36),
                          const RepaintBoundary(child: FooterSection()),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ],
                ),

                // Top Floating History Button
                Positioned(
                  top: 12,
                  right: 16,
                  child: RepaintBoundary(
                    child: BlocSelector<VidGrabCubit, VidGrabState, int>(
                      selector: (state) => state.history.length,
                      builder: (context, historyCount) {
                        return _HistoryButton(
                          count: historyCount,
                          onTap: () => _showHistorySheet(context),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MainActionCard extends StatelessWidget {
  final TextEditingController urlController;
  final VidGrabCubit cubit;

  const _MainActionCard({
    required this.urlController,
    required this.cubit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Paste URL Field (at the top, right below VidGrab Pro header & description)
          BlocSelector<VidGrabCubit, VidGrabState, PlatformType>(
            selector: (state) => state.platform,
            builder: (context, platform) {
              return UrlInputField(
                controller: urlController,
                platform: platform,
                onChanged: cubit.updateUrl,
                onPaste: cubit.pasteFromClipboard,
                onClear: () {
                  urlController.clear();
                  cubit.clearUrl();
                },
                onLoadSample: cubit.loadSampleUrl,
              );
            },
          ),
          const SizedBox(height: 14),

          // Video Inspection / Detection preview banner
          BlocSelector<VidGrabCubit, VidGrabState,
              ({VideoInspectionResult? inspection, bool isInspecting, PlatformType platform})>(
            selector: (state) => (
              inspection: state.videoInspection,
              isInspecting: state.isInspecting,
              platform: state.platform,
            ),
            builder: (context, data) {
              return _InspectionBanner(
                inspection: data.inspection,
                isInspecting: data.isInspecting,
                platform: data.platform,
              );
            },
          ),
          const SizedBox(height: 12),

          // 2. Format Toggle (Video vs MP3 Audio)
          BlocSelector<VidGrabCubit, VidGrabState, DownloadFormat>(
            selector: (state) => state.format,
            builder: (context, format) {
              return FormatSelector(
                selectedFormat: format,
                onFormatChanged: cubit.selectFormat,
              );
            },
          ),
          const SizedBox(height: 24),

          // 3. Platform Selector (YouTube, Shorts, Instagram, Facebook)
          BlocSelector<VidGrabCubit, VidGrabState, PlatformType>(
            selector: (state) => state.platform,
            builder: (context, platform) {
              return PlatformGrid(
                selectedPlatform: platform,
                onPlatformSelected: cubit.selectPlatform,
              );
            },
          ),
          const SizedBox(height: 24),

          // 4. Quality Selector (Visible only when format is Video AND platform is YouTube or Shorts)
          BlocSelector<
              VidGrabCubit,
              VidGrabState,
              ({
                bool showQuality,
                List<VideoQuality> availableQualities,
                VideoQuality quality,
                bool isInspecting,
                VideoQuality? maxQuality,
              })>(
            selector: (state) => (
              showQuality: state.format == DownloadFormat.video &&
                  (state.platform == PlatformType.youtube ||
                      state.platform == PlatformType.shorts),
              availableQualities: state.availableQualities,
              quality: state.quality,
              isInspecting: state.isInspecting,
              maxQuality: state.maxQuality,
            ),
            builder: (context, data) {
              return AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: data.showQuality
                    ? Column(
                        children: [
                          QualitySelector(
                            availableQualities: data.availableQualities,
                            selectedQuality: data.quality,
                            isInspecting: data.isInspecting,
                            maxQuality: data.maxQuality,
                            onQualitySelected: cubit.selectQuality,
                          ),
                          const SizedBox(height: 26),
                        ],
                      )
                    : const SizedBox(width: double.infinity),
              );
            },
          ),

          // 5. Main Download Button & Subtitle
          BlocSelector<
              VidGrabCubit,
              VidGrabState,
              ({
                DownloadFormat format,
                PlatformType platform,
                VideoQuality quality,
                bool isDownloading,
              })>(
            selector: (state) => (
              format: state.format,
              platform: state.platform,
              quality: state.quality,
              isDownloading: state.isDownloading,
            ),
            builder: (context, data) {
              return ActionButton(
                format: data.format,
                platform: data.platform,
                quality: data.quality,
                isDownloading: data.isDownloading,
                onPressed: cubit.startDownload,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InspectionBanner extends StatelessWidget {
  final VideoInspectionResult? inspection;
  final bool isInspecting;
  final PlatformType platform;

  const _InspectionBanner({
    required this.inspection,
    required this.isInspecting,
    required this.platform,
  });

  @override
  Widget build(BuildContext context) {
    if (inspection != null) {
      final isYouTube =
          platform == PlatformType.youtube || platform == PlatformType.shorts;
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.cardInnerTileBorder,
            ),
          ),
          child: Row(
            children: [
              if (inspection!.thumbnailUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    inspection!.thumbnailUrl!,
                    width: 52,
                    height: 40,
                    cacheWidth: 160,
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.video_library_rounded,
                      size: 24,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inspection!.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isYouTube
                          ? 'Available Quality: ${inspection!.availableQualities.map((q) => q.title).join(", ")} (Max: ${inspection!.maxQuality.title})'
                          : '${platform.displayName} Video • Ready to download',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.sparkleGold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (isInspecting) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardInnerTile,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.cardInnerTileBorder,
            ),
          ),
          child: const Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.sparkleGold,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Inspecting video & checking available resolutions...',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox(height: 6);
  }
}

class _HistoryButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _HistoryButton({
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.history_rounded,
                color: AppColors.sparkleGold,
                size: 18,
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.videoGradient.first,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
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
