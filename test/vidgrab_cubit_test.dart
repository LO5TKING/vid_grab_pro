import 'package:flutter_test/flutter_test.dart';
import 'package:vid_grab_pro/data/models/download_format.dart';
import 'package:vid_grab_pro/data/models/platform_type.dart';
import 'package:vid_grab_pro/data/models/video_quality.dart';
import 'package:vid_grab_pro/logic/cubits/vidgrab/vidgrab_cubit.dart';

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
  });
}
