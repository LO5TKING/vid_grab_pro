import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/download_format.dart';
import '../../data/models/platform_type.dart';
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

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VidGrabCubit, VidGrabState>(
      listenWhen: (prev, curr) =>
          prev.errorMessage != curr.errorMessage ||
          prev.infoMessage != curr.infoMessage ||
          prev.currentTask != curr.currentTask,
      listener: (context, state) {
        if (state.currentTask != null &&
            state.currentTask!.status.isActive &&
            _scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        } else if (state.infoMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.infoMessage!),
              backgroundColor: const Color(0xFF1B204D),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<VidGrabCubit>();

        // Sync text controller if state url changed externally (e.g. paste or sample)
        if (_urlController.text != state.url) {
          _urlController.value = TextEditingValue(
            text: state.url,
            selection: TextSelection.collapsed(offset: state.url.length),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.bgBottom,
          body: Container(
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
                  // Scrollable Content
                  SingleChildScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 24),

                        // Header (Sparkle + Download Icon, "VidGrab Pro", Subtitle)
                        const HeaderWidget(),
                        const SizedBox(height: 28),

                        // Active Download Progress Card (if any download task is active or finished)
                        if (state.currentTask != null) ...[
                          ActiveDownloadCard(
                            task: state.currentTask!,
                            onCancel: () => cubit.cancelDownload(),
                            onOpenFile: () => cubit.openFile(state.currentTask!),
                            onDismiss: () => cubit.dismissCurrentTask(),
                          ),
                        ],

                        // Main Action Card (Glassmorphism container)
                        Container(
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
                              // 1. Format Toggle (Video vs MP3 Audio)
                              FormatSelector(
                                selectedFormat: state.format,
                                onFormatChanged: (f) => cubit.selectFormat(f),
                              ),
                              const SizedBox(height: 24),

                              // 2. Platform Selector (YouTube, Shorts, Instagram, Facebook)
                              PlatformGrid(
                                selectedPlatform: state.platform,
                                onPlatformSelected: (p) => cubit.selectPlatform(p),
                              ),
                              const SizedBox(height: 24),

                              // 3. Paste URL Field
                              UrlInputField(
                                controller: _urlController,
                                platform: state.platform,
                                onChanged: (val) => cubit.updateUrl(val),
                                onPaste: () => cubit.pasteFromClipboard(),
                                onClear: () {
                                  _urlController.clear();
                                  cubit.clearUrl();
                                },
                                onLoadSample: () => cubit.loadSampleUrl(),
                              ),
                              const SizedBox(height: 18),

                              // Video Inspection / Detection preview banner
                              if (state.videoInspection != null) ...[
                                Container(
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
                                      if (state.videoInspection!.thumbnailUrl !=
                                          null)
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Image.network(
                                            state.videoInspection!
                                                .thumbnailUrl!,
                                            width: 52,
                                            height: 40,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error,
                                                    stackTrace) =>
                                                const Icon(
                                              Icons.video_library_rounded,
                                              size: 24,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              state.videoInspection!.title,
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
                                              (state.platform ==
                                                          PlatformType
                                                              .youtube ||
                                                      state.platform ==
                                                          PlatformType.shorts)
                                                  ? 'Available Quality: ${state.videoInspection!.availableQualities.map((q) => q.title).join(", ")} (Max: ${state.videoInspection!.maxQuality.title})'
                                                  : '${state.platform.displayName} Video • Ready to download',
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
                                const SizedBox(height: 18),
                              ] else if (state.isInspecting) ...[
                                Container(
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
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            AppColors.sparkleGold,
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Inspecting video & checking available resolutions...',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ] else ...[
                                const SizedBox(height: 6),
                              ],

                              // 4. Quality Selector (Visible only when format is Video AND platform is YouTube or Shorts)
                              AnimatedCrossFade(
                                duration: const Duration(milliseconds: 300),
                                crossFadeState: (state.format ==
                                            DownloadFormat.video &&
                                        (state.platform ==
                                                PlatformType.youtube ||
                                            state.platform ==
                                                PlatformType.shorts))
                                    ? CrossFadeState.showFirst
                                    : CrossFadeState.showSecond,
                                firstChild: Column(
                                  children: [
                                    QualitySelector(
                                      availableQualities:
                                          state.availableQualities,
                                      selectedQuality: state.quality,
                                      isInspecting: state.isInspecting,
                                      maxQuality: state.maxQuality,
                                      onQualitySelected: (q) =>
                                          cubit.selectQuality(q),
                                    ),
                                    const SizedBox(height: 26),
                                  ],
                                ),
                                secondChild: const SizedBox.shrink(),
                              ),

                              // 5. Main Download Button & Subtitle
                              ActionButton(
                                format: state.format,
                                platform: state.platform,
                                quality: state.quality,
                                isDownloading: state.isDownloading,
                                onPressed: () => cubit.startDownload(),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 36),

                        // Features Section ("Why Choose VidGrab Pro?")
                        const FeatureCardsSection(),

                        const SizedBox(height: 36),

                        // Footer Section
                        const FooterSection(),

                        const SizedBox(height: 32),
                      ],
                    ),
                  ),

                  // Top Floating History Button
                  Positioned(
                    top: 12,
                    right: 16,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showHistorySheet(context),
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
                              if (state.history.isNotEmpty) ...[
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
                                    '${state.history.length}',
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
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
