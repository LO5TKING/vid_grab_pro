import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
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
    int streamCount = 0;
    const int minValidVideoBytes = 256 * 1024; // Ignore bogus ~1.00KiB HLS placeholders

    int readDownloadedBytesFromDisk() {
      try {
        int total = 0;
        for (final entity in saveDir.listSync()) {
          if (entity is File &&
              entity.path.split('/').last.startsWith('$filePrefix.')) {
            total += entity.lengthSync();
          }
        }
        return total;
      } catch (_) {
        return 0;
      }
    }

    final downloadLineRegex = RegExp(
      r'\[download\]\s+([0-9.]+)%\s+of\s+(~?)\s*([0-9.]+)\s*([KMGTP]?i?B)(?:\s+at\s+([0-9.]+\s*[KMGTP]?i?B/s))?',
      caseSensitive: false,
    );

    await _progressSub?.cancel();
    _progressSub = _progressChannel.receiveBroadcastStream().listen((event) {
      if (_isCancelled || event is! Map) return;
      if (event['taskId']?.toString() != taskId) return;

      final line = event['line']?.toString() ?? '';
      final progressPercent = (event['progressPercent'] as num?)?.toDouble();

      if (line.contains('[download] Destination:')) {
        streamCount++;
        return;
      }

      if (line.contains('[Merger]') || line.contains('[ExtractAudio]')) {
        final diskBytes = readDownloadedBytesFromDisk();
        final displayBytes =
            lastTotalBytes > 0 ? lastTotalBytes : diskBytes;
        onProgress(
          receivedBytes: displayBytes,
          totalBytes: lastTotalBytes,
          progress: 0.99,
          speed: format == DownloadFormat.mp3
              ? 'Converting to MP3...'
              : 'Merging audio & video...',
        );
        return;
      }

      final match = downloadLineRegex.firstMatch(line);
      if (match != null) {
        final pct = double.tryParse(match.group(1) ?? '') ?? 0.0;
        final isApprox = (match.group(2) ?? '').isNotEmpty;
        final sizeVal = double.tryParse(match.group(3) ?? '') ?? 0.0;
        final sizeUnit = match.group(4) ?? 'B';
        final rawSpeed = match.group(5)?.trim();

        // Second stream in bv*+ba is the smaller audio track — keep video total locked
        if (streamCount >= 2 && lastTotalBytes > 0) {
          final overallProgress =
              (0.95 + (pct / 100.0) * 0.04).clamp(0.95, 0.99);
          onProgress(
            receivedBytes: lastTotalBytes,
            totalBytes: lastTotalBytes,
            progress: overallProgress,
            speed: rawSpeed ?? 'Downloading audio...',
          );
          return;
        }

        final parsedTotal = _parseSizeToBytes(sizeVal, sizeUnit);
        if (parsedTotal >= minValidVideoBytes) {
          if (!isApprox) {
            if (!hasExactTotal) {
              lastTotalBytes = parsedTotal;
              hasExactTotal = true;
            }
          } else if (!hasExactTotal &&
              (lastTotalBytes == 0 ||
                  (parsedTotal - lastTotalBytes).abs() >
                      lastTotalBytes * 0.25)) {
            lastTotalBytes = parsedTotal;
          }
        }

        final scaledRatio = format == DownloadFormat.video ? 0.95 : 0.98;
        final progress = ((pct / 100.0) * scaledRatio).clamp(0.01, 0.98);
        if (lastTotalBytes >= minValidVideoBytes) {
          lastReceivedBytes = (lastTotalBytes * (pct / 100.0)).round();
        } else {
          // yt-dlp gave a placeholder size (e.g. ~1.00KiB for HLS); read real bytes on disk
          final diskBytes = readDownloadedBytesFromDisk();
          if (diskBytes > lastReceivedBytes) {
            lastReceivedBytes = diskBytes;
          }
          if (lastTotalBytes == 0 && pct >= 5.0 && lastReceivedBytes > 0) {
            lastTotalBytes = (lastReceivedBytes / (pct / 100.0)).round();
          }
        }

        onProgress(
          receivedBytes: lastReceivedBytes,
          totalBytes: lastTotalBytes,
          progress: progress,
          speed: rawSpeed ?? 'Downloading...',
        );
      } else if (progressPercent != null &&
          progressPercent > 0 &&
          progressPercent <= 100.0 &&
          streamCount <= 1) {
        final scaledRatio = format == DownloadFormat.video ? 0.95 : 0.98;
        final progress =
            ((progressPercent / 100.0) * scaledRatio).clamp(0.01, 0.98);
        if (lastTotalBytes >= minValidVideoBytes) {
          lastReceivedBytes =
              (lastTotalBytes * (progressPercent / 100.0)).round();
        } else {
          final diskBytes = readDownloadedBytesFromDisk();
          if (diskBytes > lastReceivedBytes) {
            lastReceivedBytes = diskBytes;
          }
        }
        onProgress(
          receivedBytes: lastReceivedBytes,
          totalBytes: lastTotalBytes,
          progress: progress,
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

  int _parseSizeToBytes(double value, String unit) {
    final u = unit.trim().toUpperCase();
    switch (u) {
      case 'KIB':
      case 'KB':
        return (value * 1024).round();
      case 'MIB':
      case 'MB':
        return (value * 1024 * 1024).round();
      case 'GIB':
      case 'GB':
        return (value * 1024 * 1024 * 1024).round();
      case 'TIB':
      case 'TB':
        return (value * 1024 * 1024 * 1024 * 1024).round();
      default:
        return value.round();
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
