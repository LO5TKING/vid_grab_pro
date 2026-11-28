import 'package:flutter_test/flutter_test.dart';
import 'package:vid_grab_pro/data/models/download_format.dart';
import 'package:vid_grab_pro/data/models/platform_type.dart';
import 'package:vid_grab_pro/data/services/media_extractor_service.dart';
import 'package:vid_grab_pro/core/constants/sample_links.dart';

void main() {
  group('MediaExtractorService Tests', () {
    late MediaExtractorService service;

    setUp(() {
      service = MediaExtractorService();
    });

    tearDown(() {
      service.dispose();
    });

    test('inspectVideo returns Instagram shortcode inspection result', () async {
      final result = await service.inspectVideo(
        url: 'https://www.instagram.com/reel/C8qK1y3x_9Z/',
        platform: PlatformType.instagram,
      );

      expect(result, isNotNull);
      expect(result!.title.contains('C8qK1y3x_9Z'), isTrue);
      expect(result.author, isNotEmpty);
    });

    test('extractMedia fallback works for demo link without errors', () async {
      final media = await service.extractMedia(
        url: SampleLinks.defaults[PlatformType.instagram]!,
        platform: PlatformType.instagram,
        format: DownloadFormat.video,
      );

      expect(media.downloadUrl, isNotEmpty);
      expect(media.fileExtension, 'mp4');
    });

    test('extractMedia rejects invalid / nonexistent Instagram URLs gracefully', () async {
      expect(
        () => service.extractMedia(
          url: 'https://www.instagram.com/reel/nonexistent_fake_reel_99999/',
          platform: PlatformType.instagram,
          format: DownloadFormat.video,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('extractMedia extracts public Instagram Reel with valid video URL', () async {
      final media = await service.extractMedia(
        url: 'https://www.instagram.com/reel/CDUMkliABpa/',
        platform: PlatformType.instagram,
        format: DownloadFormat.video,
      );

      expect(media.downloadUrl, startsWith('http'));
      expect(media.fileExtension, 'mp4');
      expect(media.title, isNotEmpty);
    });

    test('extractMedia extracts public Facebook video with progressive muxed URL', () async {
      final media = await service.extractMedia(
        url: 'https://www.facebook.com/watch/?v=10153231379946729',
        platform: PlatformType.facebook,
        format: DownloadFormat.video,
      );

      expect(media.downloadUrl, startsWith('http'));
      expect(media.downloadUrl, isNot(contains(r'\u0025')));
      expect(media.fileExtension, 'mp4');
    });
  });
}
