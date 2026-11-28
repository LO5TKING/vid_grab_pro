import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/utils/formatters.dart';
import 'media_extractor_service.dart';

typedef DownloadProgressCallback = void Function({
  required int receivedBytes,
  required int totalBytes,
  required double progress,
  required String speed,
});

class DownloadCancelledException implements Exception {
  final String message;
  const DownloadCancelledException([this.message = 'Download cancelled']);

  @override
  String toString() => message;
}

class DownloadService {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 5),
      followRedirects: true,
      maxRedirects: 5,
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,video/*,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
      },
    ),
  );

  CancelToken? _cancelToken;
  StreamSubscription<List<int>>? _streamSubscription;
  Completer<void>? _streamCompleter;
  IOSink? _activeSink;
  File? _activeFile;
  bool _isCancelled = false;

  Future<String> downloadMedia({
    required ExtractedMedia media,
    required DownloadProgressCallback onProgress,
  }) async {
    _isCancelled = false;
    _cancelToken = CancelToken();

    final dir = await _getSaveDirectory();
    final sanitizedTitle = _sanitizeFileName(media.title);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filePath =
        '${dir.path}/${sanitizedTitle}_$timestamp.${media.fileExtension}';
    final file = File(filePath);

    final stopwatch = Stopwatch()..start();
    int lastReceived = 0;
    int lastCheckTime = 0;
    String currentSpeed = 'Calculating...';

    void updateSpeed(int received) {
      final elapsedMs = stopwatch.elapsedMilliseconds;
      if (elapsedMs - lastCheckTime >= 250) {
        final bytesDiff = received - lastReceived;
        final timeDiffSeconds = (elapsedMs - lastCheckTime) / 1000.0;
        if (timeDiffSeconds > 0) {
          final bytesPerSec = bytesDiff / timeDiffSeconds;
          currentSpeed = '${Formatters.formatBytes(bytesPerSec.toInt())}/s';
        }
        lastReceived = received;
        lastCheckTime = elapsedMs;
      }
    }

    try {
      if (media.stream != null) {
        bool downloadedViaChunks = false;
        if (media.totalBytes > 0 && media.downloadUrl.startsWith('http')) {
          downloadedViaChunks = await _tryDownloadQueryRangeWithDio(
            url: media.downloadUrl,
            file: file,
            totalBytes: media.totalBytes,
            onRefreshUrl: media.onRefreshUrl,
            updateSpeed: updateSpeed,
            getSpeed: () => currentSpeed,
            onProgress: onProgress,
          );
        }

        if (!downloadedViaChunks) {
          if (_isCancelled) throw const DownloadCancelledException();
          await _downloadFromStream(
            stream: media.stream!,
            file: file,
            totalBytes: media.totalBytes,
            updateSpeed: updateSpeed,
            getSpeed: () => currentSpeed,
            onProgress: onProgress,
          );
        }
      } else {
        // Dio direct download with automatic 403 / CDN recovery
        try {
          await _downloadWithDio(
            url: media.downloadUrl,
            filePath: filePath,
            totalBytes: media.totalBytes,
            updateSpeed: updateSpeed,
            getSpeed: () => currentSpeed,
            onProgress: onProgress,
          );
        } on DioException catch (dioErr) {
          final statusCode = dioErr.response?.statusCode;
          if (statusCode == 403 ||
              dioErr.type == DioExceptionType.badResponse) {
            if (file.existsSync()) {
              try {
                file.deleteSync();
              } catch (_) {}
            }

            // Retry with clean options directly on the extracted media URL
            try {
              await _dio.download(
                media.downloadUrl,
                filePath,
                cancelToken: _cancelToken,
                options: Options(
                  followRedirects: true,
                  validateStatus: (status) =>
                      status != null && status >= 200 && status < 400,
                  headers: const {
                    'User-Agent':
                        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                    'Accept': '*/*',
                  },
                ),
                onReceiveProgress: (received, total) {
                  if (_isCancelled) return;
                  final effectiveTotal = total > 0
                      ? total
                      : (media.totalBytes > 0 ? media.totalBytes : 15000000);
                  updateSpeed(received);
                  final progress =
                      (received / effectiveTotal).clamp(0.01, 0.99);
                  onProgress(
                    receivedBytes: received,
                    totalBytes: effectiveTotal,
                    progress: progress,
                    speed: currentSpeed,
                  );
                },
              );
            } catch (retryErr) {
              throw Exception(
                'Failed to download video from the link (HTTP $statusCode). '
                'The media stream may have expired or is geo-restricted.',
              );
            }
          } else {
            rethrow;
          }
        }
      }

      return filePath;
    } catch (e) {
      final isCancel = _isCancelled ||
          e is DownloadCancelledException ||
          (e is DioException && CancelToken.isCancel(e));
      if (isCancel) {
        await _cleanupPartialFile(_activeSink, file);
        throw const DownloadCancelledException();
      }
      rethrow;
    } finally {
      stopwatch.stop();
      _cancelToken = null;
      _streamSubscription = null;
      _streamCompleter = null;
      _activeSink = null;
      _activeFile = null;
    }
  }

  Future<void> _cleanupPartialFile(IOSink? sink, File? file) async {
    try {
      await sink?.close();
    } catch (_) {}
    if (file != null) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  String _userAgentForYouTubeUrl(String url) {
    final clientParam = Uri.tryParse(url)?.queryParameters['c']?.toUpperCase();
    if (clientParam == 'ANDROID_VR') {
      return 'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip';
    }
    if (clientParam == 'ANDROID') {
      return 'com.google.android.youtube/19.09.37 (Linux; U; Android 11) gzip';
    }
    if (clientParam == 'IOS') {
      return 'com.google.ios.youtube/19.29.1 (iPhone16,2; U; CPU iOS 17_5_1 like Mac OS X;)';
    }
    if (clientParam == 'TVHTML5') {
      return 'Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version';
    }
    return 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15';
  }

  /// Downloads YouTube streams using `&range=start-end` query parameters
  /// (matching YouTube's native player) with a 20s per-chunk timeout and
  /// automatic URL refresh on HTTP 403.
  Future<bool> _tryDownloadQueryRangeWithDio({
    required String url,
    required File file,
    required int totalBytes,
    Future<String?> Function()? onRefreshUrl,
    required void Function(int received) updateSpeed,
    required String Function() getSpeed,
    required DownloadProgressCallback onProgress,
  }) async {
    const int chunkSize = 8 * 1024 * 1024; // 8 MB per segment
    const int maxRetriesPerChunk = 3;
    const int maxUrlRefreshes = 8;

    final sink = file.openWrite();
    _activeSink = sink;
    _activeFile = file;
    int receivedBytes = 0;
    String currentUrl = url;
    int refreshCount = 0;

    try {
      while (receivedBytes < totalBytes) {
        if (_isCancelled) throw const DownloadCancelledException();

        final start = receivedBytes;
        final end = (start + chunkSize - 1).clamp(0, totalBytes - 1);
        int attempt = 0;

        while (true) {
          if (_isCancelled) throw const DownloadCancelledException();
          try {
            final uri = Uri.parse(currentUrl);
            final rangeUrl = uri.replace(
              queryParameters: {
                ...uri.queryParameters,
                'range': '$start-$end',
              },
            ).toString();

            final response = await _dio.get<ResponseBody>(
              rangeUrl,
              cancelToken: _cancelToken,
              options: Options(
                responseType: ResponseType.stream,
                followRedirects: true,
                receiveTimeout: const Duration(seconds: 25),
                headers: {
                  'User-Agent': _userAgentForYouTubeUrl(currentUrl),
                  'Accept': '*/*',
                },
                validateStatus: (status) =>
                    status != null && status >= 200 && status < 300,
              ),
            );

            final stream = response.data?.stream;
            if (stream == null) {
              throw Exception('Empty response stream');
            }

            int chunkReceived = 0;
            await for (final data in stream) {
              if (_isCancelled) throw const DownloadCancelledException();
              sink.add(data);
              chunkReceived += data.length;
              receivedBytes += data.length;
              updateSpeed(receivedBytes);

              final progress = (receivedBytes / totalBytes).clamp(0.0, 1.0);
              onProgress(
                receivedBytes: receivedBytes,
                totalBytes: totalBytes,
                progress: progress,
                speed: getSpeed(),
              );
            }

            if (chunkReceived == 0) {
              throw Exception('Server returned 0 bytes for range $start-$end');
            }
            break;
          } on DownloadCancelledException {
            rethrow;
          } on DioException catch (e) {
            if (_isCancelled || CancelToken.isCancel(e)) {
              throw const DownloadCancelledException();
            }

            final status = e.response?.statusCode;
            if (status == 403 || status == 416) {
              if (onRefreshUrl != null && refreshCount < maxUrlRefreshes) {
                try {
                  final refreshed = await onRefreshUrl();
                  if (_isCancelled) throw const DownloadCancelledException();
                  if (refreshed != null && refreshed.isNotEmpty) {
                    currentUrl = refreshed;
                    refreshCount++;
                    if (receivedBytes > start) break;
                    continue;
                  }
                } catch (refreshErr) {
                  if (refreshErr is DownloadCancelledException) rethrow;
                }
              }

              if (start == 0) {
                await _cleanupPartialFile(sink, file);
                _activeSink = null;
                _activeFile = null;
                return false;
              }
            }

            attempt++;
            if (attempt >= maxRetriesPerChunk) rethrow;
            await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
            if (receivedBytes > start) break;
          } catch (_) {
            if (_isCancelled) throw const DownloadCancelledException();
            attempt++;
            if (attempt >= maxRetriesPerChunk) rethrow;
            await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
            if (receivedBytes > start) break;
          }
        }
      }

      await sink.flush();
      await sink.close();
      _activeSink = null;
      _activeFile = null;
      return true;
    } catch (e) {
      await _cleanupPartialFile(sink, file);
      _activeSink = null;
      _activeFile = null;
      if (_isCancelled || e is DownloadCancelledException) {
        throw const DownloadCancelledException();
      }
      if (receivedBytes == 0) {
        return false;
      }
      rethrow;
    }
  }

  Future<void> _downloadFromStream({
    required Stream<List<int>> stream,
    required File file,
    required int totalBytes,
    required void Function(int received) updateSpeed,
    required String Function() getSpeed,
    required DownloadProgressCallback onProgress,
  }) async {
    final sink = file.openWrite();
    _activeSink = sink;
    _activeFile = file;
    int receivedBytes = 0;
    final effectiveTotal = totalBytes > 0 ? totalBytes : 1;

    final completer = Completer<void>();
    _streamCompleter = completer;

    _streamSubscription = stream.listen(
      (chunk) {
        if (_isCancelled) return;
        sink.add(chunk);
        receivedBytes += chunk.length;
        updateSpeed(receivedBytes);

        final progress = (receivedBytes / effectiveTotal).clamp(0.0, 1.0);
        onProgress(
          receivedBytes: receivedBytes,
          totalBytes: effectiveTotal,
          progress: progress,
          speed: getSpeed(),
        );
      },
      onError: (err) async {
        await _cleanupPartialFile(sink, file);
        if (!completer.isCompleted) {
          completer.completeError(
            _isCancelled ? const DownloadCancelledException() : err,
          );
        }
      },
      onDone: () async {
        if (_isCancelled) {
          await _cleanupPartialFile(sink, file);
          if (!completer.isCompleted) {
            completer.completeError(const DownloadCancelledException());
          }
          return;
        }
        await sink.flush();
        await sink.close();
        _activeSink = null;
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );

    await completer.future;
  }

  Future<void> _downloadWithDio({
    required String url,
    required String filePath,
    required int totalBytes,
    required void Function(int received) updateSpeed,
    required String Function() getSpeed,
    required DownloadProgressCallback onProgress,
  }) async {
    await _dio.download(
      url,
      filePath,
      cancelToken: _cancelToken,
      options: Options(
        followRedirects: true,
        validateStatus: (status) =>
            status != null && status >= 200 && status < 300,
      ),
      onReceiveProgress: (received, total) {
        if (_isCancelled) return;
        final effectiveTotal =
            total > 0 ? total : (totalBytes > 0 ? totalBytes : 6031199);
        updateSpeed(received);
        final progress = (received / effectiveTotal).clamp(0.01, 0.99);
        onProgress(
          receivedBytes: received,
          totalBytes: effectiveTotal,
          progress: progress,
          speed: getSpeed(),
        );
      },
    );
  }

  void cancel() {
    _isCancelled = true;
    _cancelToken?.cancel('User cancelled download');
    _streamSubscription?.cancel();
    _streamSubscription = null;

    final sink = _activeSink;
    final file = _activeFile;
    _activeSink = null;
    _activeFile = null;
    unawaited(_cleanupPartialFile(sink, file));

    if (_streamCompleter != null && !_streamCompleter!.isCompleted) {
      _streamCompleter!.completeError(const DownloadCancelledException());
    }
  }

  Future<void> openFile(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await OpenFilex.open(filePath);
    }
  }

  Future<Directory> _getSaveDirectory() async {
    try {
      if (Platform.isAndroid) {
        // Standard user-facing Download directory on Android
        final publicDownload = Directory('/storage/emulated/0/Download');
        if (await publicDownload.exists()) {
          return publicDownload;
        }
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) return extDir;
      } else if (Platform.isIOS) {
        // On iOS: getApplicationDocumentsDirectory() with UIFileSharingEnabled
        // makes files immediately accessible in the native Files app
        // under "On My iPhone / iPad -> VidGrab Pro"
        return await getApplicationDocumentsDirectory();
      } else if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
        final downloadsDir = await getDownloadsDirectory();
        if (downloadsDir != null) return downloadsDir;
      }
    } catch (_) {}
    return await getApplicationDocumentsDirectory();
  }

  String _sanitizeFileName(String name) {
    return name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(' ', '_')
        .trim();
  }
}
