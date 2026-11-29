import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/sample_links.dart';
import '../../../data/models/download_format.dart';
import '../../../data/models/download_item.dart';
import '../../../data/models/platform_type.dart';
import '../../../data/models/video_quality.dart';
import '../../../data/models/video_quality_exception.dart';
import '../../../data/services/android_ytdlp_service.dart';
import '../../../data/services/download_service.dart';
import '../../../data/services/media_extractor_service.dart';
import 'vidgrab_state.dart';

class VidGrabCubit extends Cubit<VidGrabState> {
  final MediaExtractorService _extractorService;
  final DownloadService _downloadService;
  final AndroidYtDlpService _androidYtDlpService;
  Timer? _debounceTimer;
  bool _userSelectedQuality = false;
  String? _cancelledTaskId;

  VidGrabCubit({
    MediaExtractorService? extractorService,
    DownloadService? downloadService,
    AndroidYtDlpService? androidYtDlpService,
  })  : _extractorService = extractorService ?? MediaExtractorService(),
        _downloadService = downloadService ?? DownloadService(),
        _androidYtDlpService = androidYtDlpService ?? AndroidYtDlpService(),
        super(const VidGrabState());

  void selectFormat(DownloadFormat format) {
    emit(state.copyWith(
      format: format,
      errorMessage: () => null,
      infoMessage: () => null,
    ));
  }

  void selectPlatform(PlatformType platform) {
    emit(state.copyWith(
      platform: platform,
      errorMessage: () => null,
      infoMessage: () => null,
    ));
  }

  void selectQuality(VideoQuality quality) {
    // Check if the requested quality is in the available list
    if (state.availableQualities.isNotEmpty &&
        !state.availableQualities.contains(quality)) {
      final maxTitle = state.maxQuality?.title ?? '480p';
      emit(state.copyWith(
        errorMessage: () =>
            'Requested quality (${quality.title}) is not available. The best quality available for this video is $maxTitle.',
      ));
      return;
    }

    _userSelectedQuality = true;
    emit(state.copyWith(
      quality: quality,
      errorMessage: () => null,
      infoMessage: () => null,
    ));
  }

  void updateUrl(String url) {
    final cleanUrl = url.trim();
    final urlChanged = cleanUrl != state.url.trim();
    if (urlChanged) {
      _userSelectedQuality = false;
    }
    final detected = PlatformType.detectFromUrl(cleanUrl);
    final platform = detected ?? state.platform;

    emit(state.copyWith(
      url: url,
      platform: platform,
      errorMessage: () => null,
      infoMessage: () => null,
    ));

    _debounceTimer?.cancel();
    if (cleanUrl.isEmpty) {
      emit(state.copyWith(
        availableQualities: VideoQuality.defaultQualities,
        maxQuality: () => null,
        videoInspection: () => null,
        isInspecting: false,
      ));
      return;
    }

    // Debounce inspecting video for available qualities
    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      inspectVideoQualities(cleanUrl, platform);
    });
  }

  bool _useAndroidYtDlp(String url, PlatformType platform) {
    return _androidYtDlpService.isSupported &&
        (platform == PlatformType.youtube ||
            platform == PlatformType.shorts ||
            AndroidYtDlpService.isYouTubeUrl(url));
  }

  Future<void> inspectVideoQualities(String url, PlatformType platform) async {
    emit(state.copyWith(isInspecting: true));
    try {
      VideoInspectionResult? result;
      if (_useAndroidYtDlp(url, platform)) {
        result = await _androidYtDlpService.inspectVideo(url);
      }
      result ??= await _extractorService.inspectVideo(
        url: url,
        platform: platform,
      );

      // Ignore stale inspection result if URL changed while inspecting
      if (state.url.trim() != url.trim()) return;

      if (result != null && result.availableQualities.isNotEmpty) {
        final inspection = result;
        VideoQuality targetQuality = state.quality;
        String? infoMsg;

        if (!_userSelectedQuality) {
          // By default, select the maximum available quality for this video
          targetQuality = inspection.maxQuality;
        } else if (!inspection.availableQualities.contains(state.quality)) {
          // If user-selected quality is not available, clamp to max available
          targetQuality = inspection.maxQuality;
          infoMsg =
              'Best quality available for this video is ${inspection.maxQuality.title}.';
        }

        emit(state.copyWith(
          isInspecting: false,
          availableQualities: inspection.availableQualities,
          maxQuality: () => inspection.maxQuality,
          videoInspection: () => inspection,
          quality: targetQuality,
          infoMessage: () => infoMsg,
        ));
      } else {
        emit(state.copyWith(isInspecting: false));
      }
    } catch (_) {
      if (state.url.trim() == url.trim()) {
        emit(state.copyWith(isInspecting: false));
      }
    }
  }

  Future<void> pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data != null && data.text != null && data.text!.trim().isNotEmpty) {
        updateUrl(data.text!.trim());
        emit(state.copyWith(
          infoMessage: () => 'Link pasted from clipboard',
        ));
      }
    } catch (_) {}
  }

  void clearUrl() {
    _debounceTimer?.cancel();
    _userSelectedQuality = false;
    emit(state.copyWith(
      url: '',
      availableQualities: VideoQuality.defaultQualities,
      maxQuality: () => null,
      videoInspection: () => null,
      isInspecting: false,
      errorMessage: () => null,
      infoMessage: () => null,
    ));
  }

  void loadSampleUrl() {
    final sample = SampleLinks.forPlatform(state.platform);
    updateUrl(sample);
  }

  Future<void> startDownload() async {
    final inputUrl = state.url.trim();
    if (inputUrl.isEmpty) {
      emit(state.copyWith(
        errorMessage: () => 'Please enter or paste a valid URL',
      ));
      return;
    }

    // Quality check before starting download
    if (state.format == DownloadFormat.video &&
        state.maxQuality != null &&
        state.quality.height > state.maxQuality!.height) {
      emit(state.copyWith(
        quality: state.maxQuality!,
        errorMessage: () =>
            'Requested quality (${state.quality.title}) is not available. The best quality available for this video is ${state.maxQuality!.title}.',
      ));
      return;
    }

    final taskId = DateTime.now().millisecondsSinceEpoch.toString();
    final initialTitle = state.videoInspection?.title ??
        (state.platform == PlatformType.instagram
            ? 'Instagram Video'
            : state.platform == PlatformType.facebook
                ? 'Facebook Video'
                : 'Preparing ${state.format.name.toUpperCase()}...');

    var task = DownloadTask(
      id: taskId,
      url: inputUrl,
      title: initialTitle,
      author: state.videoInspection?.author ?? state.platform.displayName,
      thumbnailUrl: state.videoInspection?.thumbnailUrl,
      format: state.format,
      platform: state.platform,
      quality: state.format == DownloadFormat.video ? state.quality : null,
      status: DownloadStatus.downloading,
      progress: 0.02,
      speed: 'Connecting...',
      createdAt: DateTime.now(),
    );

    emit(state.copyWith(
      currentTask: () => task,
      errorMessage: () => null,
      infoMessage: () => null,
    ));

    _cancelledTaskId = null;

    try {
      final requestedQuality = state.format == DownloadFormat.video
          ? (!_userSelectedQuality && state.maxQuality == null
              ? null
              : state.quality)
          : null;

      late final String savedPath;
      if (_useAndroidYtDlp(inputUrl, state.platform)) {
        final saveDir = await _downloadService.getSaveDirectory();
        int lastEmitMs = 0;
        double lastEmitProgress = -1;
        final progressWatch = Stopwatch()..start();

        final result = await _androidYtDlpService.download(
          taskId: taskId,
          url: inputUrl,
          format: state.format,
          quality: requestedQuality,
          saveDir: saveDir,
          title: initialTitle,
          onStatus: (statusMsg) {
            if (_cancelledTaskId == taskId) return;
            task = task.copyWith(speed: statusMsg);
            emit(state.copyWith(currentTask: () => task));
          },
          onProgress: ({
            required int receivedBytes,
            required int totalBytes,
            required double progress,
            required String speed,
          }) {
            if (_cancelledTaskId == taskId) return;
            final nowMs = progressWatch.elapsedMilliseconds;
            final progressDelta = (progress - lastEmitProgress).abs();
            if (nowMs - lastEmitMs < 80 &&
                progressDelta < 0.01 &&
                progress < 1.0) {
              return;
            }
            lastEmitMs = nowMs;
            lastEmitProgress = progress;

            task = task.copyWith(
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
              progress: progress,
              speed: speed,
            );
            emit(state.copyWith(currentTask: () => task));
          },
        );

        if (_cancelledTaskId == taskId) {
          throw const DownloadCancelledException();
        }

        savedPath = result.filePath;
        task = task.copyWith(totalBytes: result.totalBytes);
      } else {
        // 1. Extract media stream & info
        final extracted = await _extractorService.extractMedia(
          url: inputUrl,
          platform: state.platform,
          format: state.format,
          quality: requestedQuality,
        );

        if (_cancelledTaskId == taskId) {
          throw const DownloadCancelledException();
        }

        task = task.copyWith(
          title: extracted.title,
          author: extracted.author,
          thumbnailUrl: extracted.thumbnailUrl,
          totalBytes: extracted.totalBytes,
          quality: extracted.resolvedQuality ?? task.quality,
          speed: 'Starting...',
          status: DownloadStatus.downloading,
        );
        emit(state.copyWith(currentTask: () => task));

        // 2. Download media
        int lastEmitMs = 0;
        double lastEmitProgress = -1;
        final progressWatch = Stopwatch()..start();

        savedPath = await _downloadService.downloadMedia(
          media: extracted,
          onProgress: ({
            required int receivedBytes,
            required int totalBytes,
            required double progress,
            required String speed,
          }) {
            if (_cancelledTaskId == taskId) return;
            final nowMs = progressWatch.elapsedMilliseconds;
            final progressDelta = (progress - lastEmitProgress).abs();
            if (nowMs - lastEmitMs < 80 &&
                progressDelta < 0.01 &&
                progress < 1.0) {
              return;
            }
            lastEmitMs = nowMs;
            lastEmitProgress = progress;

            task = task.copyWith(
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
              progress: progress,
              speed: speed,
            );
            emit(state.copyWith(currentTask: () => task));
          },
        );
      }

      if (_cancelledTaskId == taskId) {
        throw const DownloadCancelledException();
      }

      // 3. Mark completed
      final completedTask = task.copyWith(
        status: DownloadStatus.completed,
        progress: 1.0,
        filePath: savedPath,
        receivedBytes:
            task.totalBytes > 0 ? task.totalBytes : task.receivedBytes,
      );

      final updatedHistory = [completedTask, ...state.history];
      emit(state.copyWith(
        currentTask: () => completedTask,
        history: updatedHistory,
        infoMessage: () => 'Downloaded successfully!',
      ));
    } on VideoQualityNotAvailableException catch (e) {
      if (_cancelledTaskId == taskId) return;
      final failedTask = task.copyWith(
        status: DownloadStatus.failed,
        errorMessage: e.message,
      );
      emit(state.copyWith(
        currentTask: () => failedTask,
        quality: e.maxAvailableQuality,
        maxQuality: () => e.maxAvailableQuality,
        errorMessage: () => e.message,
      ));
    } on DownloadCancelledException {
      // Only update if cancelDownload() hasn't already updated or dismissed this task
      if (state.currentTask?.id == taskId &&
          state.currentTask?.status != DownloadStatus.cancelled) {
        final cancelledTask = task.copyWith(
          status: DownloadStatus.cancelled,
          speed: 'Cancelled',
          errorMessage: 'Download cancelled',
        );
        emit(state.copyWith(
          currentTask: () => cancelledTask,
          infoMessage: () => 'Download cancelled',
        ));
      }
    } catch (e) {
      if (_cancelledTaskId == taskId) return;
      if (e.toString().toLowerCase().contains('cancelled')) {
        final cancelledTask = task.copyWith(
          status: DownloadStatus.cancelled,
          speed: 'Cancelled',
          errorMessage: 'Download cancelled',
        );
        emit(state.copyWith(
          currentTask: () => cancelledTask,
          infoMessage: () => 'Download cancelled',
        ));
      } else {
        final failedTask = task.copyWith(
          status: DownloadStatus.failed,
          errorMessage: e.toString().replaceAll('Exception: ', ''),
        );
        emit(state.copyWith(
          currentTask: () => failedTask,
          errorMessage: () => 'Download failed: ${failedTask.errorMessage}',
        ));
      }
    }
  }

  void cancelDownload() {
    final current = state.currentTask;
    if (current != null && current.status.isActive) {
      _cancelledTaskId = current.id;
      _downloadService.cancel();
      _androidYtDlpService.cancel();
      _extractorService.resetYouTubeClient();

      final cancelledTask = current.copyWith(
        status: DownloadStatus.cancelled,
        speed: 'Cancelled',
        errorMessage: 'Download cancelled',
      );
      emit(state.copyWith(
        currentTask: () => cancelledTask,
        infoMessage: () => 'Download cancelled',
      ));
    }
  }

  void dismissCurrentTask() {
    emit(state.copyWith(currentTask: () => null));
  }

  Future<void> openFile(DownloadTask task) async {
    if (task.filePath != null) {
      try {
        await _downloadService.openFile(task.filePath!);
      } catch (e) {
        emit(state.copyWith(
          errorMessage: () => 'Could not open file: $e',
        ));
      }
    }
  }

  void clearHistory() {
    emit(state.copyWith(history: const []));
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    _extractorService.dispose();
    _androidYtDlpService.dispose();
    return super.close();
  }
}
