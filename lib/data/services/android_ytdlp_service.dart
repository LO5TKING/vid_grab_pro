import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import '../../core/utils/formatters.dart';
import '../models/download_format.dart';
import '../models/video_quality.dart';
import 'download_service.dart';
import 'media_extractor_service.dart';

/// Bridges Dart to `youtubedl-android` (`yt-dlp` + `ffmpeg` native libraries)
/// via MethodChannel/EventChannel on Android.
class AndroidYtDlpService {
  static const MethodChannel _channel =
      MethodChannel('com.example.vid_grab_pro/youtubedl');
  static const EventChannel _progressChannel =
      EventChannel('com.example.vid_grab_pro/youtubedl_progress');

  StreamSubscription<dynamic>? _progressSub;
  String? _activeTaskId;
  bool _isCancelled = false;

  bool get isSupported => Platform.isAndroid;

  static bool isYouTubeUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('youtube.com') || lower.contains('youtu.be');
  }

  Future<VideoInspectionResult?> inspectVideo(String url) async {
    if (!isSupported) return null;
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'inspectVideo',
        {'url': cleanUrl},
      ).timeout(const Duration(seconds: 25));

      if (result == null) return null;

      final title = result['title']?.toString() ?? 'YouTube Video';
      final author = result['author']?.toString();
      final thumbnailUrl = result['thumbnailUrl']?.toString();
      final formats = result['formats'] as List<dynamic>? ?? const [];

      final availableSet = <VideoQuality>{};
      for (final f in formats) {
        if (f is! Map) continue;
        final vcodec = f['vcodec']?.toString() ?? 'none';
        if (vcodec == 'none') continue;
        final width = (f['width'] as num?)?.toInt() ?? 0;
        final height = (f['height'] as num?)?.toInt() ?? 0;
        if (width > 0 || height > 0) {
          availableSet.add(VideoQuality.fromResolution(width, height));
        }
      }

      if (availableSet.isEmpty) return null;
      final available = availableSet.toList()
        ..sort((a, b) => b.height.compareTo(a.height));

      return VideoInspectionResult(
        title: title,
        author: author,
        thumbnailUrl: thumbnailUrl,
        availableQualities: available,
        maxQuality: available.first,
      );
    } catch (_) {
      return null;
    }
  }

  Future<({String filePath, int totalBytes})> download({
    required String taskId,
    required String url,
    required DownloadFormat format,
    required VideoQuality? quality,
    required Directory saveDir,
    required String title,
    required void Function(String status) onStatus,
    required DownloadProgressCallback onProgress,
  }) async {
    _isCancelled = false;
    _activeTaskId = taskId;

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedBase = DownloadService.sanitizeFileName(
      title.isEmpty ? 'YouTube_Video' : title,
    );
    final ext = format == DownloadFormat.mp3 ? 'mp3' : 'mp4';
    final filePrefix = '${sanitizedBase}_$timestamp';
    final outputTemplate = '${saveDir.path}/$filePrefix.%(ext)s';
    final expectedFinalPath = '${saveDir.path}/$filePrefix.$ext';

    int lastTotalBytes = 0;
    int lastReceivedBytes = 0;
    bool hasExactTotal = false;

    await _progressSub?.cancel();
    _progressSub = _progressChannel.receiveBroadcastStream().listen((event) {
      if (_isCancelled || event is! Map) return;
      if (event['taskId']?.toString() != taskId) return;

      final line = event['line']?.toString() ?? '';
      final progressPercent = (event['progressPercent'] as num?)?.toDouble();

      if (line.startsWith('VIDGRAB:')) {
        final parts = line.substring(8).split('|');
        if (parts.length >= 4) {
          final downloaded =
              double.tryParse(parts[0].trim())?.round() ?? lastReceivedBytes;
          final exactTotal = double.tryParse(parts[1].trim())?.round();
          final estTotal = double.tryParse(parts[2].trim())?.round();
          final speedNum = double.tryParse(parts[3].trim());

          lastReceivedBytes = downloaded;

          // Lock total size once known: prefer exactTotal, otherwise lock first valid estimate
          if (exactTotal != null && exactTotal >= downloaded && exactTotal > 0) {
            if (!hasExactTotal || exactTotal > lastTotalBytes) {
              lastTotalBytes = exactTotal;
              hasExactTotal = true;
            }
          } else if (!hasExactTotal && lastTotalBytes == 0) {
            if (estTotal != null && estTotal >= downloaded && estTotal > 0) {
              lastTotalBytes = estTotal;
            } else if (progressPercent != null &&
                progressPercent >= 2.0 &&
                progressPercent <= 100.0 &&
                downloaded > 0) {
              lastTotalBytes = (downloaded / (progressPercent / 100.0)).round();
            }
          }

          if (lastTotalBytes > 0 && downloaded > lastTotalBytes) {
            lastTotalBytes = downloaded;
          }

          final speedStr = (speedNum != null && speedNum > 0)
              ? '${Formatters.formatBytes(speedNum.toInt())}/s'
              : 'Downloading...';
          final progress = (progressPercent != null &&
                  progressPercent > 0 &&
                  progressPercent <= 100.0)
              ? (progressPercent / 100.0).clamp(0.01, 0.99)
              : (lastTotalBytes > 0
                  ? (downloaded / lastTotalBytes).clamp(0.01, 0.99)
                  : 0.05);

          onProgress(
            receivedBytes: downloaded,
            totalBytes: lastTotalBytes,
            progress: progress,
            speed: speedStr,
          );
        }
      } else if (line.contains('[Merger]') || line.contains('[ExtractAudio]')) {
        onStatus('Merging audio & video...');
      } else if (progressPercent != null && progressPercent > 0) {
        onProgress(
          receivedBytes: lastReceivedBytes,
          totalBytes: lastTotalBytes,
          progress: (progressPercent / 100.0).clamp(0.01, 0.99),
          speed: 'Downloading...',
        );
      }
    });

    try {
      await _channel.invokeMethod('downloadVideo', {
        'taskId': taskId,
        'url': url.trim(),
        'format': format.name,
        'targetHeight': quality?.height ?? 2160,
        'outputTemplate': outputTemplate,
      });

      if (_isCancelled) {
        await _cleanupOutputFiles(saveDir, filePrefix);
        throw const DownloadCancelledException();
      }

      String resolvedPath = expectedFinalPath;
      if (!await File(resolvedPath).exists()) {
        final prefixWithDot = '$filePrefix.';
        await for (final entity in saveDir.list()) {
          if (entity is File &&
              entity.path.split('/').last.startsWith(prefixWithDot)) {
            resolvedPath = entity.path;
            break;
          }
        }
      }

      final fileSize = await File(resolvedPath).exists()
          ? await File(resolvedPath).length()
          : lastTotalBytes;

      return (
        filePath: resolvedPath,
        totalBytes: fileSize > 0 ? fileSize : lastTotalBytes,
      );
    } on PlatformException catch (e) {
      await _cleanupOutputFiles(saveDir, filePrefix);
      if (_isCancelled || e.code == 'CANCELLED') {
        throw const DownloadCancelledException();
      }
      throw Exception(e.message ?? 'YouTube download failed');
    } finally {
      await _progressSub?.cancel();
      _progressSub = null;
      if (_activeTaskId == taskId) {
        _activeTaskId = null;
      }
    }
  }

  Future<void> _cleanupOutputFiles(Directory dir, String prefix) async {
    try {
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.split('/').last.startsWith(prefix)) {
          await entity.delete();
        }
      }
    } catch (_) {}
  }

  Future<void> cancel() async {
    _isCancelled = true;
    final taskId = _activeTaskId;
    if (taskId != null && isSupported) {
      try {
        await _channel.invokeMethod('cancelDownload', {'taskId': taskId});
      } catch (_) {}
    }
  }

  void dispose() {
    _progressSub?.cancel();
  }
}
