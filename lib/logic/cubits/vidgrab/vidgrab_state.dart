import 'package:equatable/equatable.dart';
import '../../../data/models/download_format.dart';
import '../../../data/models/download_item.dart';
import '../../../data/models/platform_type.dart';
import '../../../data/models/video_quality.dart';
import '../../../data/services/media_extractor_service.dart';

class VidGrabState extends Equatable {
  final DownloadFormat format;
  final PlatformType platform;
  final VideoQuality quality;
  final List<VideoQuality> availableQualities;
  final bool isInspecting;
  final VideoQuality? maxQuality;
  final VideoInspectionResult? videoInspection;
  final String url;
  final DownloadTask? currentTask;
  final List<DownloadTask> history;
  final String? errorMessage;
  final String? infoMessage;

  const VidGrabState({
    this.format = DownloadFormat.video,
    this.platform = PlatformType.youtube,
    this.quality = VideoQuality.fhd1080p,
    this.availableQualities = VideoQuality.defaultQualities,
    this.isInspecting = false,
    this.maxQuality,
    this.videoInspection,
    this.url = '',
    this.currentTask,
    this.history = const [],
    this.errorMessage,
    this.infoMessage,
  });

  bool get isDownloading =>
      currentTask != null && currentTask!.status.isActive;

  bool get canDownload => url.trim().isNotEmpty && !isDownloading;

  VidGrabState copyWith({
    DownloadFormat? format,
    PlatformType? platform,
    VideoQuality? quality,
    List<VideoQuality>? availableQualities,
    bool? isInspecting,
    VideoQuality? Function()? maxQuality,
    VideoInspectionResult? Function()? videoInspection,
    String? url,
    DownloadTask? Function()? currentTask,
    List<DownloadTask>? history,
    String? Function()? errorMessage,
    String? Function()? infoMessage,
  }) {
    return VidGrabState(
      format: format ?? this.format,
      platform: platform ?? this.platform,
      quality: quality ?? this.quality,
      availableQualities: availableQualities ?? this.availableQualities,
      isInspecting: isInspecting ?? this.isInspecting,
      maxQuality: maxQuality != null ? maxQuality() : this.maxQuality,
      videoInspection:
          videoInspection != null ? videoInspection() : this.videoInspection,
      url: url ?? this.url,
      currentTask: currentTask != null ? currentTask() : this.currentTask,
      history: history ?? this.history,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      infoMessage: infoMessage != null ? infoMessage() : this.infoMessage,
    );
  }

  @override
  List<Object?> get props => [
        format,
        platform,
        quality,
        availableQualities,
        isInspecting,
        maxQuality,
        videoInspection,
        url,
        currentTask,
        history,
        errorMessage,
        infoMessage,
      ];
}
