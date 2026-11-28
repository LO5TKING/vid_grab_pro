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

class DownloadService {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 120),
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
        // Stream download from youtube_explode
        final sink = file.openWrite();
        int receivedBytes = 0;
        final totalBytes = media.totalBytes > 0 ? media.totalBytes : 1;

        final completer = Completer<void>();

        _streamSubscription = media.stream!.listen(
          (chunk) {
            if (_isCancelled) {
              sink.close();
              if (file.existsSync()) file.deleteSync();
              return;
            }
            sink.add(chunk);
            receivedBytes += chunk.length;
            updateSpeed(receivedBytes);

            final progress = (receivedBytes / totalBytes).clamp(0.0, 1.0);
            onProgress(
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
              progress: progress,
              speed: currentSpeed,
            );
          },
          onError: (err) {
            sink.close();
            if (!completer.isCompleted) completer.completeError(err);
          },
          onDone: () async {
            await sink.flush();
            await sink.close();
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

        await completer.future;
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
          (e is DioException && CancelToken.isCancel(e));
      if (isCancel) {
        if (file.existsSync()) {
          try {
            file.deleteSync();
          } catch (_) {}
        }
        throw Exception('Download was cancelled');
      }
      rethrow;
    } finally {
      stopwatch.stop();
    }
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
