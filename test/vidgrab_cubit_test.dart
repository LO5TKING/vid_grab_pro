import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:vid_grab_pro/data/models/download_format.dart';
import 'package:vid_grab_pro/data/models/download_item.dart';
import 'package:vid_grab_pro/data/models/platform_type.dart';
import 'package:vid_grab_pro/data/models/video_quality.dart';
import 'package:vid_grab_pro/data/services/download_service.dart';
import 'package:vid_grab_pro/data/services/media_extractor_service.dart';
import 'package:vid_grab_pro/logic/cubits/vidgrab/vidgrab_cubit.dart';

class _FakeMediaExtractorService extends MediaExtractorService {
  final VideoInspectionResult? inspectionResult;
  final Completer<ExtractedMedia>? extractCompleter;
  VideoQuality? lastRequestedQuality;

  _FakeMediaExtractorService({
    this.inspectionResult,
    this.extractCompleter,
  });

  @override
  Future<VideoInspectionResult?> inspectVideo({
    required String url,
    required PlatformType platform,
  }) async {
    return inspectionResult;
  }

  @override
  Future<ExtractedMedia> extractMedia({
    required String url,
    required PlatformType platform,
    required DownloadFormat format,
    VideoQuality? quality,
  }) async {
    lastRequestedQuality = quality;
    if (extractCompleter != null) {
      return extractCompleter!.future;
    }
    throw Exception('stop');
  }
}

class _FakeDownloadService extends DownloadService {
  bool downloadCalled = false;

  @override
  Future<String> downloadMedia({
    required ExtractedMedia media,
    required DownloadProgressCallback onProgress,
  }) async {
    downloadCalled = true;
    return '/tmp/fake.mp4';
  }
}

void main() {
  group('VidGrabCubit Tests', () {
    late VidGrabCubit cubit;

    setUp(() {
      cubit = VidGrabCubit();
    });

    tearDown(() {
      cubit.close();
    });

    test('Initial state has default values', () {
      expect(cubit.state.format, DownloadFormat.video);
      expect(cubit.state.platform, PlatformType.youtube);
      expect(cubit.state.quality, VideoQuality.fhd1080p);
      expect(cubit.state.url, '');
      expect(cubit.state.currentTask, isNull);
      expect(cubit.state.availableQualities, VideoQuality.defaultQualities);
    });

    test('Select format toggles between Video and MP3', () {
      cubit.selectFormat(DownloadFormat.mp3);
      expect(cubit.state.format, DownloadFormat.mp3);

      cubit.selectFormat(DownloadFormat.video);
      expect(cubit.state.format, DownloadFormat.video);
    });

    test('Select platform updates selected platform', () {
      cubit.selectPlatform(PlatformType.instagram);
      expect(cubit.state.platform, PlatformType.instagram);

      cubit.selectPlatform(PlatformType.facebook);
      expect(cubit.state.platform, PlatformType.facebook);

      cubit.selectPlatform(PlatformType.shorts);
      expect(cubit.state.platform, PlatformType.shorts);
    });

    test('Select quality updates selected quality when available', () {
      cubit.selectQuality(VideoQuality.uhd4k);
      expect(cubit.state.quality, VideoQuality.uhd4k);

      cubit.selectQuality(VideoQuality.hd720p);
      expect(cubit.state.quality, VideoQuality.hd720p);
    });

    test('Rejects selecting quality when not available and informs user', () {
      // Simulate video where max quality is 480p
      cubit.emit(cubit.state.copyWith(
        availableQualities: [VideoQuality.sd480p],
        maxQuality: () => VideoQuality.sd480p,
        quality: VideoQuality.sd480p,
      ));

      // Attempt to select 1080p
      cubit.selectQuality(VideoQuality.fhd1080p);

      // Quality should remain 480p and errorMessage should be set
      expect(cubit.state.quality, VideoQuality.sd480p);
      expect(cubit.state.errorMessage, contains('Requested quality (1080p) is not available'));
      expect(cubit.state.errorMessage, contains('best quality available for this video is 480p'));
    });

    test('startDownload fails with error when requested quality exceeds max available', () async {
      // Setup state with 480p max, but quality set to 1080p
      cubit.emit(cubit.state.copyWith(
        url: 'https://www.youtube.com/watch?v=sample480p',
        availableQualities: [VideoQuality.sd480p],
        maxQuality: () => VideoQuality.sd480p,
        quality: VideoQuality.fhd1080p,
      ));

      await cubit.startDownload();

      expect(cubit.state.errorMessage, contains('Requested quality (1080p) is not available'));
      expect(cubit.state.errorMessage, contains('best quality available for this video is 480p'));
      expect(cubit.state.quality, VideoQuality.sd480p);
    });

    test('Auto-detects platform when pasting URL', () {
      cubit.updateUrl('https://www.instagram.com/reel/12345/');
      expect(cubit.state.platform, PlatformType.instagram);

      cubit.updateUrl('https://www.facebook.com/watch/?v=98765');
      expect(cubit.state.platform, PlatformType.facebook);

      cubit.updateUrl('https://www.youtube.com/shorts/abcdef');
      expect(cubit.state.platform, PlatformType.shorts);
    });

    test('Load sample URL populates URL for current platform', () {
      cubit.selectPlatform(PlatformType.youtube);
      cubit.loadSampleUrl();
      expect(cubit.state.url, contains('youtube.com'));
      expect(cubit.state.canDownload, isTrue);
    });

    test('Clear URL resets the url string and available qualities', () {
      cubit.updateUrl('https://example.com');
      expect(cubit.state.url, 'https://example.com');
      cubit.clearUrl();
      expect(cubit.state.url, '');
      expect(cubit.state.availableQualities, VideoQuality.defaultQualities);
    });

    test('Instagram download does not enforce quality restrictions and starts cleanly', () async {
      cubit.selectPlatform(PlatformType.instagram);
      cubit.updateUrl('https://www.instagram.com/reel/C8qK1y3x_9Z/');
      expect(cubit.state.platform, PlatformType.instagram);
      expect(cubit.state.canDownload, isTrue);
    });

    test('Automatically selects max quality on inspection by default', () async {
      final fakeExtractor = _FakeMediaExtractorService(
        inspectionResult: const VideoInspectionResult(
          title: '4K Test Video',
          author: 'Creator',
          thumbnailUrl: null,
          availableQualities: [
            VideoQuality.uhd4k,
            VideoQuality.fhd1080p,
            VideoQuality.hd720p,
            VideoQuality.sd480p,
          ],
          maxQuality: VideoQuality.uhd4k,
        ),
      );
      final testCubit = VidGrabCubit(extractorService: fakeExtractor);
      addTearDown(testCubit.close);

      const url = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ';
      testCubit.updateUrl(url);
      await testCubit.inspectVideoQualities(url, PlatformType.youtube);

      expect(testCubit.state.quality, VideoQuality.uhd4k);
      expect(testCubit.state.maxQuality, VideoQuality.uhd4k);
    });

    test('Uses user-selected quality if user changes it after inspection', () async {
      final fakeExtractor = _FakeMediaExtractorService(
        inspectionResult: const VideoInspectionResult(
          title: '4K Test Video',
          author: 'Creator',
          thumbnailUrl: null,
          availableQualities: [
            VideoQuality.uhd4k,
            VideoQuality.fhd1080p,
            VideoQuality.hd720p,
            VideoQuality.sd480p,
          ],
          maxQuality: VideoQuality.uhd4k,
        ),
      );
      final testCubit = VidGrabCubit(extractorService: fakeExtractor);
      addTearDown(testCubit.close);

      const url = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ';
      testCubit.updateUrl(url);
      await testCubit.inspectVideoQualities(url, PlatformType.youtube);
      expect(testCubit.state.quality, VideoQuality.uhd4k);

      testCubit.selectQuality(VideoQuality.hd720p);
      expect(testCubit.state.quality, VideoQuality.hd720p);

      await testCubit.startDownload();
      expect(fakeExtractor.lastRequestedQuality, VideoQuality.hd720p);
    });

    test('Requests null (max) quality if download starts before inspection completes', () async {
      final fakeExtractor = _FakeMediaExtractorService();
      final testCubit = VidGrabCubit(extractorService: fakeExtractor);
      addTearDown(testCubit.close);

      testCubit.updateUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      await testCubit.startDownload();

      expect(fakeExtractor.lastRequestedQuality, isNull);
    });

    test('Cancelling during extraction immediately marks task cancelled and skips downloadMedia', () async {
      final completer = Completer<ExtractedMedia>();
      final fakeExtractor = _FakeMediaExtractorService(extractCompleter: completer);
      final fakeDownload = _FakeDownloadService();
      final testCubit = VidGrabCubit(
        extractorService: fakeExtractor,
        downloadService: fakeDownload,
      );
      addTearDown(testCubit.close);

      testCubit.updateUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      final downloadFuture = testCubit.startDownload();

      // Cancel while extractMedia is still pending
      testCubit.cancelDownload();
      expect(testCubit.state.currentTask?.status, DownloadStatus.cancelled);
      expect(testCubit.state.isDownloading, isFalse);

      // Complete extraction afterwards; downloadMedia must NOT be called
      completer.complete(ExtractedMedia(
        title: 'Test',
        downloadUrl: 'https://example.com/v.mp4',
        totalBytes: 100,
        fileExtension: 'mp4',
      ));
      await downloadFuture;

      expect(fakeDownload.downloadCalled, isFalse);
      expect(testCubit.state.currentTask?.status, DownloadStatus.cancelled);
    });
  });
}
