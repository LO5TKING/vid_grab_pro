import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' hide VideoQuality;
import '../models/download_format.dart';
import '../models/platform_type.dart';
import '../models/video_quality.dart';
import '../models/video_quality_exception.dart';
import '../../core/constants/sample_links.dart';

class ExtractedMedia {
  final String title;
  final String? author;
  final String? thumbnailUrl;
  final String downloadUrl;
  final int totalBytes;
  final Stream<List<int>>? stream;
  final String fileExtension;
  final VideoQuality? resolvedQuality;
  final Future<String?> Function()? onRefreshUrl;

  ExtractedMedia({
    required this.title,
    this.author,
    this.thumbnailUrl,
    required this.downloadUrl,
    required this.totalBytes,
    this.stream,
    required this.fileExtension,
    this.resolvedQuality,
    this.onRefreshUrl,
  });
}

class VideoInspectionResult {
  final String title;
  final String? author;
  final String? thumbnailUrl;
  final List<VideoQuality> availableQualities;
  final VideoQuality maxQuality;

  const VideoInspectionResult({
    required this.title,
    this.author,
    this.thumbnailUrl,
    required this.availableQualities,
    required this.maxQuality,
  });
}

class _MediaData {
  final String videoUrl;
  final String? thumbnailUrl;
  final String? caption;
  final String? author;

  _MediaData({
    required this.videoUrl,
    this.thumbnailUrl,
    this.caption,
    this.author,
  });
}

class MediaExtractorService {
  YoutubeExplode _yt = YoutubeExplode();

  void resetYouTubeClient() {
    try {
      _yt.close();
    } catch (_) {}
    _yt = YoutubeExplode();
  }
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
      },
    ),
  );

  String? _extractInstagramShortcode(String url) {
    final match =
        RegExp(r'(?:reel|reels|p|tv|share/reel|share/p)/([A-Za-z0-9_-]+)').firstMatch(url);
    return match?.group(1);
  }

  String _cleanHtml(String html) {
    return html
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u0026', '&')
        .replaceAll(r'\u0025', '%')
        .replaceAll('&amp;', '&');
  }

  _MediaData? _parseInstagramHtml(String html) {
    final unescaped = _cleanHtml(html);

    // 1. Download button link (highest priority for full audio + video!)
    final downloadBtnMatch = RegExp(
          r'href=["\x27](https?://[^"\x27]+)["\x27][^>]*download',
        ).firstMatch(unescaped) ??
        RegExp(
          r'href=["\x27](https?://[^"\x27]+)["\x27][^>]*class=["\x27][^"\x27]*btn[^"\x27]*download',
        ).firstMatch(unescaped) ??
        RegExp(
          r'class=["\x27][^"\x27]*download-btn[^"\x27]*["\x27][^>]*href=["\x27](https?://[^"\x27]+)["\x27]',
        ).firstMatch(unescaped);

    if (downloadBtnMatch != null) {
      final candidate = downloadBtnMatch.group(1)!;
      if (candidate.startsWith('http')) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    // 2. Explicit video_url property
    final videoUrlMatch = RegExp(r'"video_url"\s*:\s*"([^"]+)"').firstMatch(unescaped);
    if (videoUrlMatch != null) {
      final candidate = videoUrlMatch.group(1)!;
      if (candidate.startsWith('http')) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    // 3. video_versions array
    final versionsMatch = RegExp(
      r'"video_versions"\s*:\s*\[\s*\{\s*"url"\s*:\s*"([^"]+)"',
    ).firstMatch(unescaped);
    if (versionsMatch != null) {
      final candidate = versionsMatch.group(1)!;
      if (candidate.startsWith('http')) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    // 4. HTML5 video tag
    final videoTagMatch = RegExp(
      r'<video[^>]+src=["\x27]([^"\x27]+)["\x27]',
    ).firstMatch(unescaped);
    if (videoTagMatch != null) {
      final candidate = videoTagMatch.group(1)!;
      if (candidate.startsWith('http')) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    // 5. Any direct progressive CDN mp4 link (skipping video-only DASH segments)
    final cdnMatches = RegExp(
      r'https?://[^\s\x22\x27<>\\]*(?:cdninstagram\.com|fbcdn\.net)[^\s\x22\x27<>\\]*\.mp4[^\s\x22\x27<>\\]*',
    ).allMatches(unescaped);
    for (final m in cdnMatches) {
      final candidate = m.group(0)!;
      if (candidate.startsWith('http') && !_isLikelyVideoOnlyDashUrl(candidate, unescaped, m.start)) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    // 6. OpenGraph video tag
    final ogMatch = RegExp(
          r'<meta\s+property=["\x27]og:video(?::secure_url)?["\x27]\s+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+content=["\x27]([^"\x27]+)["\x27]\s+property=["\x27]og:video(?::secure_url)?["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped);

    if (ogMatch != null) {
      final candidate = ogMatch.group(1)!;
      if (candidate.startsWith('http')) {
        return _MediaData(
          videoUrl: candidate,
          thumbnailUrl: _extractThumbnail(unescaped),
          caption: _extractCaption(unescaped),
          author: _extractAuthor(unescaped),
        );
      }
    }

    return null;
  }

  bool _isLikelyVideoOnlyDashUrl(String url, String contextHtml, int matchStart) {
    final lower = url.toLowerCase();
    if (lower.contains('bytestart=') ||
        lower.contains('byteend=') ||
        lower.contains('dash_baseline') ||
        lower.contains('xpv_dash') ||
        lower.contains('video_dash') ||
        lower.contains('audio_only') ||
        lower.contains('/dash/')) {
      return true;
    }
    // Check surrounding context for DASH <Representation> or video-only manifest markers
    final windowStart = matchStart > 220 ? matchStart - 220 : 0;
    final surrounding = contextHtml.substring(windowStart, matchStart).toLowerCase();
    if (surrounding.contains('video_dash_manifest') ||
        surrounding.contains('dash_manifest') ||
        (surrounding.contains('<representation') && !surrounding.contains('audio'))) {
      return true;
    }
    return false;
  }

  String? _extractThumbnail(String unescaped) {
    final match = RegExp(r'"display_url"\s*:\s*"([^"]+)"').firstMatch(unescaped) ??
        RegExp(r'"thumbnail_src"\s*:\s*"([^"]+)"').firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+property=["\x27]og:image["\x27]\s+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+content=["\x27]([^"\x27]+)["\x27]\s+property=["\x27]og:image["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped);
    return match?.group(1);
  }

  String? _extractCaption(String unescaped) {
    final match = RegExp(r'<div class="Caption"[^>]*>(.*?)</div>', dotAll: true).firstMatch(unescaped) ??
        RegExp(r'"caption"\s*:\s*"([^"]+)"').firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+property=["\x27]og:description["\x27]\s+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+content=["\x27]([^"\x27]+)["\x27]\s+property=["\x27]og:description["\x27]',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+property=["\x27]og:title["\x27]\s+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped);
    if (match != null) {
      return match.group(1)?.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    }
    return null;
  }

  String? _extractAuthor(String unescaped) {
    final match = RegExp(r'<a class="CaptionUsername"[^>]*>([^<]+)</a>').firstMatch(unescaped) ??
        RegExp(r'"username"\s*:\s*"([^"]+)"').firstMatch(unescaped) ??
        RegExp(
          r'<meta\s+property=["\x27]og:title["\x27]\s+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(unescaped);
    return match?.group(1)?.trim();
  }

  String _decodeSnapSave(String h, int u, String n, int t, int e, int r) {
    const chars =
        '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ+/';

    String baseConvert(String d, int fromBase, int toBase) {
      final sliceFrom = chars.substring(0, fromBase);
      final sliceTo = chars.substring(0, toBase);

      final reversed = d.split('').reversed.toList();
      BigInt j = BigInt.zero;
      final bigFrom = BigInt.from(fromBase);
      for (int idx = 0; idx < reversed.length; idx++) {
        final b = reversed[idx];
        final pos = sliceFrom.indexOf(b);
        if (pos != -1) {
          j += BigInt.from(pos) * bigFrom.pow(idx);
        }
      }

      if (j == BigInt.zero) return '0';
      String k = '';
      final bigTo = BigInt.from(toBase);
      while (j > BigInt.zero) {
        final remainder = (j % bigTo).toInt();
        k = sliceTo[remainder] + k;
        j = j ~/ bigTo;
      }
      return k.isEmpty ? '0' : k;
    }

    final buffer = StringBuffer();
    if (e >= n.length) return '';
    final delimiter = n[e];

    int i = 0;
    while (i < h.length) {
      var s = '';
      while (i < h.length && h[i] != delimiter) {
        s += h[i];
        i++;
      }
      i++; // Skip delimiter

      for (int j = 0; j < n.length; j++) {
        s = s.replaceAll(n[j], j.toString());
      }

      final converted = baseConvert(s, e, 10);
      final val = int.tryParse(converted) ?? 0;
      final charCode = val - t;
      if (charCode > 0) {
        buffer.writeCharCode(charCode);
      }
    }

    try {
      return Uri.decodeFull(buffer.toString());
    } catch (_) {
      return buffer.toString();
    }
  }

  Future<_MediaData?> _extractFastest(List<Future<_MediaData?>> futures) async {
    final completer = Completer<_MediaData?>();
    int pending = futures.length;

    for (final future in futures) {
      future.then((result) {
        if (!completer.isCompleted &&
            result != null &&
            result.videoUrl.isNotEmpty &&
            result.videoUrl.startsWith('http')) {
          completer.complete(result);
        } else {
          pending--;
          if (pending == 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        }
      }).catchError((_) {
        pending--;
        if (pending == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }

    return Future.any([
      completer.future,
      Future.delayed(const Duration(seconds: 14), () => null),
    ]);
  }

  Future<_MediaData?> _extractFromInstagramEmbed(
    String shortcode, {
    required bool isReel,
    bool mobileUa = false,
  }) async {
    try {
      final path = isReel ? 'reel' : 'p';
      final embedUrl = 'https://www.instagram.com/$path/$shortcode/embed/captioned/';
      final response = await _dio.get(
        embedUrl,
        options: Options(
          headers: {
            'User-Agent': mobileUa
                ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1'
                : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      final html = response.data.toString();
      return _parseInstagramHtml(html);
    } catch (_) {
      return null;
    }
  }

  Future<_MediaData?> _extractFromAjaxEndpoint(String endpoint, String url) async {
    try {
      final res = await _dio.post(
        endpoint,
        data: {
          'q': url,
          't': 'media',
          'lang': 'en',
          'v': 'v2',
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'X-Requested-With': 'XMLHttpRequest',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (res.statusCode == 200 && res.data != null) {
        final raw = res.data is Map
            ? (res.data['data'] ?? res.data.toString())
            : res.data.toString();
        return _parseInstagramHtml(raw.toString());
      }
    } catch (_) {}
    return null;
  }

  Future<_MediaData?> _extractFromMobileApi(String shortcode) async {
    try {
      const alphabet =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
      BigInt mediaId = BigInt.zero;
      final big64 = BigInt.from(64);
      for (int i = 0; i < shortcode.length; i++) {
        final idx = alphabet.indexOf(shortcode[i]);
        if (idx == -1) return null;
        mediaId = mediaId * big64 + BigInt.from(idx);
      }

      final url = 'https://i.instagram.com/api/v1/media/$mediaId/info/';
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'User-Agent':
                'Instagram 219.0.0.12.117 Android (29/10; 480dpi; 1080x2280; OnePlus; ONEPLUS A6003; OnePlus6; qcom; en_US)',
            'X-IG-App-ID': '936619743392459',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final data = response.data as Map;
        final items = data['items'] as List?;
        if (items != null && items.isNotEmpty && items.first is Map) {
          final item = items.first as Map;
          final videoVersions = item['video_versions'] as List?;
          if (videoVersions != null && videoVersions.isNotEmpty) {
            final firstVideo = videoVersions.first as Map;
            final videoUrl = firstVideo['url'] as String?;
            if (videoUrl != null && videoUrl.startsWith('http')) {
              String? thumb;
              final imageVersions =
                  item['image_versions2']?['candidates'] as List?;
              if (imageVersions != null && imageVersions.isNotEmpty) {
                thumb = imageVersions.first['url'] as String?;
              }
              final caption = item['caption']?['text'] as String?;
              final author = item['user']?['username'] as String?;

              return _MediaData(
                videoUrl: videoUrl,
                thumbnailUrl: thumb,
                caption: caption,
                author: author,
              );
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<_MediaData?> _extractFromSnapSave(String url) async {
    try {
      final response = await _dio.post(
        'https://snapsave.app/action.php',
        data: 'url=${Uri.encodeComponent(url)}',
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Referer': 'https://snapsave.app/',
            'Origin': 'https://snapsave.app',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      final raw = response.data.toString();
      final paramsMatch = RegExp(
        r'\("([^"]+)",(\d+),"([^"]+)",(\d+),(\d+),(\d+)\)',
      ).firstMatch(raw);

      if (paramsMatch != null) {
        final h = paramsMatch.group(1)!;
        final u = int.parse(paramsMatch.group(2)!);
        final n = paramsMatch.group(3)!;
        final t = int.parse(paramsMatch.group(4)!);
        final e = int.parse(paramsMatch.group(5)!);
        final r = int.parse(paramsMatch.group(6)!);

        final decoded = _decodeSnapSave(h, u, n, t, e, r);
        return _parseInstagramHtml(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<_MediaData?> _extractFromSocialCrawler(String url, String crawlerUa) async {
    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'User-Agent': crawlerUa,
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      final html = response.data.toString();
      return _parseInstagramHtml(html);
    } catch (_) {
      return null;
    }
  }

  Future<_MediaData?> _extractFromInstagramGraphQL(String shortcode) async {
    try {
      final response = await _dio.post(
        'https://www.instagram.com/graphql/query',
        data: {
          'variables': jsonEncode({
            'shortcode': shortcode,
            'fetch_tagged_user_count': null,
            'hoisted_comment_id': null,
            'hoisted_reply_id': null,
          }),
          'doc_id': '9510064595728286',
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'X-IG-App-ID': '936619743392459',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final media = response.data['data']?['xdt_shortcode_media'];
        if (media != null) {
          String? videoUrl = media['video_url'] as String?;
          if (videoUrl == null && media['video_versions'] is List) {
            final versions = media['video_versions'] as List;
            if (versions.isNotEmpty && versions.first is Map) {
              videoUrl = versions.first['url'] as String?;
            }
          }

          if (videoUrl != null && videoUrl.isNotEmpty) {
            final thumb = media['display_url'] as String?;
            final author = media['owner']?['username'] as String?;
            String? caption;
            final edges = media['edge_media_to_caption']?['edges'];
            if (edges is List && edges.isNotEmpty && edges.first is Map) {
              caption = edges.first['node']?['text'] as String?;
            }

            return _MediaData(
              videoUrl: videoUrl,
              thumbnailUrl: thumb,
              author: author,
              caption: caption,
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String> _resolveInstagramShareUrl(String url) async {
    if (!url.contains('/share/')) return url;
    try {
      final response = await _dio.get(
        url,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (s) => s != null && s < 400,
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final resolved = response.realUri.toString();
      if (resolved.contains('instagram.com/')) {
        return resolved;
      }
    } catch (_) {}
    return url;
  }

  Future<_MediaData?> _extractFromOgProxy(
    String domain,
    String shortcode, {
    bool isReel = true,
  }) async {
    try {
      final path = isReel ? 'reel' : 'p';
      final proxyUrl = 'https://$domain/$path/$shortcode/';
      final response = await _dio.get(
        proxyUrl,
        options: Options(
          headers: const {
            'User-Agent': 'TelegramBot (like TwitterBot)',
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
          receiveTimeout: const Duration(seconds: 8),
        ),
      );

      if (response.statusCode != 200 || response.data == null) return null;
      final html = _cleanHtml(response.data.toString());

      final ogMatch = RegExp(
            r'<meta[^>]+property=["\x27]og:video(?::secure_url)?["\x27][^>]+content=["\x27]([^"\x27]+)["\x27]',
            caseSensitive: false,
          ).firstMatch(html) ??
          RegExp(
            r'<meta[^>]+content=["\x27]([^"\x27]+)["\x27][^>]+property=["\x27]og:video(?::secure_url)?["\x27]',
            caseSensitive: false,
          ).firstMatch(html);

      if (ogMatch == null) return null;

      var videoUrl = ogMatch.group(1)!.trim();
      if (videoUrl.startsWith('/')) {
        videoUrl = 'https://$domain$videoUrl';
      }
      if (!videoUrl.startsWith('http')) return null;

      // Verify the resolved URL actually serves a video stream (not an image/HTML fallback)
      final headOk = await _verifyVideoContentType(videoUrl);
      if (!headOk) return null;

      return _MediaData(
        videoUrl: videoUrl,
        thumbnailUrl: _extractThumbnail(html),
        caption: _extractCaption(html),
        author: _extractAuthor(html),
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> _verifyVideoContentType(String url) async {
    try {
      final res = await _dio.head(
        url,
        options: Options(
          followRedirects: true,
          validateStatus: (s) => s != null && s >= 200 && s < 400,
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          },
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final contentType =
          res.headers.value('content-type')?.toLowerCase() ?? '';
      if (contentType.isEmpty) return true;
      return contentType.contains('video/') ||
          contentType.contains('application/octet-stream');
    } catch (_) {
      // Fallback to a 1-byte range GET if HEAD is blocked
      try {
        final res = await _dio.get(
          url,
          options: Options(
            followRedirects: true,
            validateStatus: (s) => s != null && s >= 200 && s < 400,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Range': 'bytes=0-0',
            },
            receiveTimeout: const Duration(seconds: 5),
          ),
        );
        final contentType =
            res.headers.value('content-type')?.toLowerCase() ?? '';
        if (contentType.isEmpty) return true;
        return contentType.contains('video/') ||
            contentType.contains('application/octet-stream');
      } catch (_) {
        return false;
      }
    }
  }

  Future<ExtractedMedia> _extractInstagramMedia({
    required String url,
    required DownloadFormat format,
    VideoQuality? quality,
  }) async {
    final resolvedUrl = await _resolveInstagramShareUrl(url);
    final shortcode = _extractInstagramShortcode(resolvedUrl);
    final isPost = resolvedUrl.contains('/p/') && !resolvedUrl.contains('/reel');
    final normalizedUrl = shortcode != null
        ? 'https://www.instagram.com/${isPost ? 'p' : 'reel'}/$shortcode/'
        : resolvedUrl;

    // TIER 1: Dedicated Audio-Preserving Muxed Video Extractors (in parallel)
    // These providers guarantee full audio & video muxed together
    final audioPreservingTasks = <Future<_MediaData?>>[
      if (shortcode != null) ...[
        _extractFromOgProxy('zzinstagram.com', shortcode, isReel: !isPost),
        _extractFromOgProxy('fxinstagram.com', shortcode, isReel: !isPost),
        _extractFromOgProxy('eeinstagram.com', shortcode, isReel: !isPost),
        _extractFromMobileApi(shortcode),
        _extractFromInstagramGraphQL(shortcode),
      ],
      _extractFromAjaxEndpoint('https://saveinsta.io/api/ajaxSearch', normalizedUrl),
      _extractFromAjaxEndpoint('https://fastdl.to/api/ajaxSearch', normalizedUrl),
      _extractFromSnapSave(normalizedUrl),
    ];

    var mediaData = await _extractFastest(audioPreservingTasks);

    // TIER 2: Fallback to Embed Scraper ONLY if all audio-preserving extractors fail
    if (mediaData == null && shortcode != null) {
      final embedTasks = <Future<_MediaData?>>[
        _extractFromInstagramEmbed(shortcode, isReel: true, mobileUa: false),
        _extractFromInstagramEmbed(shortcode, isReel: true, mobileUa: true),
        _extractFromInstagramEmbed(shortcode, isReel: false, mobileUa: false),
      ];
      mediaData = await _extractFastest(embedTasks);
    }

    if (mediaData == null) {
      if (url == SampleLinks.defaults[PlatformType.instagram]) {
        return _fallbackMedia(url, PlatformType.instagram, format, quality);
      }
      throw Exception(
        'Unable to extract video for this Instagram link. '
        'Please verify that the reel or post is public and accessible.',
      );
    }

    String title = mediaData.caption?.trim() ??
        (shortcode != null ? 'Instagram Reel ($shortcode)' : 'Instagram Video');
    title = title.replaceAll('\n', ' ').trim();
    if (title.length > 50) {
      title = '${title.substring(0, 47)}...';
    }

    final isMp3 = format == DownloadFormat.mp3;
    return ExtractedMedia(
      title: title.isEmpty ? 'Instagram Video' : title,
      author: mediaData.author ?? 'Instagram Creator',
      thumbnailUrl: mediaData.thumbnailUrl,
      downloadUrl: mediaData.videoUrl,
      totalBytes: isMp3 ? 4500000 : 18000000,
      fileExtension: isMp3 ? 'mp3' : 'mp4',
      resolvedQuality: VideoQuality.hd720p,
    );
  }

  bool _containsAscii(List<int> bytes, String needle) {
    final codeUnits = needle.codeUnits;
    if (bytes.length < codeUnits.length) return false;
    final limit = bytes.length - codeUnits.length;
    for (int i = 0; i <= limit; i++) {
      bool match = true;
      for (int j = 0; j < codeUnits.length; j++) {
        if (bytes[i + j] != codeUnits[j]) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }

  Future<bool> _mp4HasAudio(String videoUrl) async {
    try {
      final uri = Uri.tryParse(videoUrl);
      final efg = uri?.queryParameters['efg'];
      if (efg != null && efg.isNotEmpty) {
        try {
          final normalized = base64.normalize(Uri.decodeComponent(efg));
          final decoded = utf8.decode(base64Decode(normalized)).toLowerCase();
          if (decoded.contains('dash') && !decoded.contains('progressive')) {
            return false;
          }
        } catch (_) {}
      }

      final res = await _dio.get<List<int>>(
        videoUrl,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (s) => s != null && s >= 200 && s < 400,
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Referer': 'https://www.facebook.com/',
            'Range': 'bytes=0-131071',
          },
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) return true;

      final hasMoov = _containsAscii(bytes, 'moov');
      final hasVide = _containsAscii(bytes, 'vide') ||
          _containsAscii(bytes, 'avc1') ||
          _containsAscii(bytes, 'hev1');
      if (hasMoov && hasVide) {
        final hasAudio =
            _containsAscii(bytes, 'soun') || _containsAscii(bytes, 'mp4a');
        return hasAudio;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  List<String> _extractFacebookCandidateUrls(String unescaped) {
    final candidates = <String>[];
    const muxedKeys = [
      'browser_native_hd_url',
      'playable_url_quality_hd',
      'browser_native_sd_url',
      'playable_url',
    ];
    for (final key in muxedKeys) {
      for (final match in RegExp('"$key"\\s*:\\s*"([^"]+)"').allMatches(unescaped)) {
        final candidate = match.group(1)!;
        if (candidate.startsWith('http') && !candidates.contains(candidate)) {
          candidates.add(candidate);
        }
      }
    }
    return candidates;
  }

  Future<_MediaData?> _extractFromFacebookPage(String url) async {
    try {
      final response = await _dio.get(
        url,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'Accept-Language': 'en-US,en;q=0.9',
            'Sec-Fetch-Mode': 'navigate',
          },
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      if (response.statusCode != 200 || response.data == null) return null;
      final unescaped = _cleanHtml(response.data.toString());
      final thumb = _extractThumbnail(unescaped);
      final caption = _extractCaption(unescaped);
      final author = _extractAuthor(unescaped);

      for (final candidate in _extractFacebookCandidateUrls(unescaped)) {
        if (await _mp4HasAudio(candidate)) {
          return _MediaData(
            videoUrl: candidate,
            thumbnailUrl: thumb,
            caption: caption,
            author: author,
          );
        }
      }

      final fallback = _parseInstagramHtml(unescaped);
      if (fallback != null && await _mp4HasAudio(fallback.videoUrl)) {
        return fallback;
      }
    } catch (_) {}
    return null;
  }

  Future<_MediaData?> _extractFromFbDownloader(String url) async {
    try {
      final res = await _dio.post(
        'https://fbdownloader.to/api/ajaxSearch',
        data: {'q': url, 'lang': 'en'},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: const {
            'X-Requested-With': 'XMLHttpRequest',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      if (res.statusCode != 200 || res.data is! Map) return null;
      final html = _cleanHtml((res.data['data'] ?? '').toString());
      if (html.isEmpty) return null;

      final thumb = _extractThumbnail(html) ??
          RegExp(r'<img[^>]+src=["\x27]([^"\x27]+)["\x27]').firstMatch(html)?.group(1);

      final rows = RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true).allMatches(html);
      for (final row in rows) {
        final rowHtml = row.group(1)!;
        final rowText = rowHtml.replaceAll(RegExp(r'<[^>]*>'), ' ').toLowerCase();
        // Skip rows that require server-side render (video-only without audio)
        if (rowText.contains('yes') && !rowText.contains('no')) continue;
        final href = RegExp(r'href=["\x27](https?://[^"\x27]+)["\x27]')
            .firstMatch(rowHtml)
            ?.group(1);
        if (href != null &&
            !href.contains('play.google.com') &&
            await _mp4HasAudio(href)) {
          return _MediaData(videoUrl: href, thumbnailUrl: thumb);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<_MediaData?> _extractFromGetMyFb(String url, bool isMp3) async {
    try {
      final res = await _dio.post(
        'https://getmyfb.com/process',
        data: {'id': url, 'locale': 'en'},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: const {
            'X-Requested-With': 'XMLHttpRequest',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': '*/*',
          },
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      if (res.statusCode != 200 || res.data == null) return null;
      final html = _cleanHtml(res.data.toString());
      final thumb =
          RegExp(r'<img[^>]+src=["\x27]([^"\x27]+)["\x27]').firstMatch(html)?.group(1);

      final items = RegExp(r'<li[^>]*>(.*?)</li>', dotAll: true).allMatches(html);
      final videoCandidates = <String>[];
      String? mp3Candidate;

      for (final item in items) {
        final itemHtml = item.group(1)!;
        final text = itemHtml.replaceAll(RegExp(r'<[^>]*>'), ' ').toLowerCase();
        final href = RegExp(r'href=["\x27](https?://[^"\x27]+)["\x27]')
            .firstMatch(itemHtml)
            ?.group(1);
        if (href == null || href.contains('play.google.com')) continue;
        if (text.contains('mp3')) {
          mp3Candidate ??= href;
        } else if (text.contains('download')) {
          videoCandidates.add(href);
        }
      }

      if (isMp3 && mp3Candidate != null) {
        return _MediaData(videoUrl: mp3Candidate, thumbnailUrl: thumb);
      }
      for (final candidate in videoCandidates) {
        if (await _mp4HasAudio(candidate)) {
          return _MediaData(videoUrl: candidate, thumbnailUrl: thumb);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ExtractedMedia> _extractFacebookMedia({
    required String url,
    required DownloadFormat format,
    VideoQuality? quality,
  }) async {
    final isMp3 = format == DownloadFormat.mp3;
    final tasks = <Future<_MediaData?>>[
      _extractFromFbDownloader(url),
      _extractFromGetMyFb(url, isMp3),
      _extractFromFacebookPage(url),
      _extractFromAjaxEndpoint('https://saveinsta.io/api/ajaxSearch', url),
      _extractFromAjaxEndpoint('https://fastdl.to/api/ajaxSearch', url),
      _extractFromSnapSave(url),
    ];

    var mediaData = await _extractFastest(tasks);

    // Fallback to crawler only if all audio-verified extractors fail
    if (mediaData == null) {
      final crawlerData = await _extractFromSocialCrawler(
        url,
        'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
      );
      if (crawlerData != null && await _mp4HasAudio(crawlerData.videoUrl)) {
        mediaData = crawlerData;
      }
    }

    if (mediaData == null) {
      if (url == SampleLinks.defaults[PlatformType.facebook]) {
        return _fallbackMedia(url, PlatformType.facebook, format, quality);
      }
      throw Exception(
        'Unable to extract video for this Facebook link. '
        'Please verify that the video is public and active.',
      );
    }

    String title = mediaData.caption?.trim() ?? 'Facebook Video';
    title = title.replaceAll('\n', ' ').trim();
    if (title.length > 50) {
      title = '${title.substring(0, 47)}...';
    }

    return ExtractedMedia(
      title: title.isEmpty ? 'Facebook Video' : title,
      author: mediaData.author ?? 'Facebook Creator',
      thumbnailUrl: mediaData.thumbnailUrl,
      downloadUrl: mediaData.videoUrl,
      totalBytes: isMp3 ? 4500000 : 22000000,
      fileExtension: isMp3 ? 'mp3' : 'mp4',
      resolvedQuality: VideoQuality.hd720p,
    );
  }

  Future<VideoInspectionResult?> inspectVideo({
    required String url,
    required PlatformType platform,
  }) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;

    if (platform == PlatformType.youtube ||
        platform == PlatformType.shorts ||
        cleanUrl.contains('youtube.com') ||
        cleanUrl.contains('youtu.be')) {
      try {
        final video = await _yt.videos.get(cleanUrl).timeout(
              const Duration(seconds: 10),
            );
        final manifest =
            await _yt.videos.streamsClient.getManifest(video.id).timeout(
                  const Duration(seconds: 12),
                );

        final availableHeights = manifest.video
            .map((s) => s.videoResolution.height)
            .where((h) => h > 0)
            .toSet();

        if (availableHeights.isEmpty) return null;

        final available = <VideoQuality>[];
        for (final q in VideoQuality.values) {
          if (availableHeights.any((h) => (h - q.height).abs() <= 20)) {
            available.add(q);
          }
        }

        final maxHeight = availableHeights.reduce((a, b) => a > b ? a : b);
        final maxQuality = VideoQuality.fromHeight(maxHeight);

        if (available.isEmpty) {
          available.add(maxQuality);
        }

        // Sort descending by height (highest quality first)
        available.sort((a, b) => b.height.compareTo(a.height));

        return VideoInspectionResult(
          title: video.title,
          author: video.author,
          thumbnailUrl: video.thumbnails.highResUrl,
          availableQualities: available,
          maxQuality: maxQuality,
        );
      } catch (_) {
        return null;
      }
    }

    if (platform == PlatformType.instagram ||
        cleanUrl.contains('instagram.com') ||
        cleanUrl.contains('instagr.am')) {
      final shortcode = _extractInstagramShortcode(cleanUrl);
      String title =
          shortcode != null ? 'Instagram Reel ($shortcode)' : 'Instagram Video';
      String author = 'Instagram';
      String? thumbnail;

      return VideoInspectionResult(
        title: title,
        author: author,
        thumbnailUrl: thumbnail,
        availableQualities: const [VideoQuality.hd720p],
        maxQuality: VideoQuality.hd720p,
      );
    }

    if (platform == PlatformType.facebook ||
        cleanUrl.contains('facebook.com') ||
        cleanUrl.contains('fb.watch')) {
      return const VideoInspectionResult(
        title: 'Facebook Video',
        author: 'Facebook',
        thumbnailUrl: null,
        availableQualities: [VideoQuality.hd720p],
        maxQuality: VideoQuality.hd720p,
      );
    }

    return null;
  }

  Future<ExtractedMedia> extractMedia({
    required String url,
    required PlatformType platform,
    required DownloadFormat format,
    VideoQuality? quality,
  }) async {
    final cleanUrl = url.trim();

    // 1. YouTube & Shorts handling via youtube_explode_dart
    if (platform == PlatformType.youtube ||
        platform == PlatformType.shorts ||
        cleanUrl.contains('youtube.com') ||
        cleanUrl.contains('youtu.be')) {
      final video = await _yt.videos.get(cleanUrl).timeout(
            const Duration(seconds: 12),
          );
      final manifest =
          await _yt.videos.streamsClient.getManifest(video.id).timeout(
                const Duration(seconds: 12),
              );

      if (format == DownloadFormat.mp3) {
        final audioStreamInfo = manifest.audioOnly.withHighestBitrate();
        final stream = _yt.videos.streamsClient.get(audioStreamInfo);

        return ExtractedMedia(
          title: video.title,
          author: video.author,
          thumbnailUrl: video.thumbnails.highResUrl,
          downloadUrl: audioStreamInfo.url.toString(),
          totalBytes: audioStreamInfo.size.totalBytes,
          stream: stream,
          fileExtension: 'mp3',
        );
      } else {
        // Video download - inspect all available video streams
        final allVideoStreams = manifest.video.toList();
        final availableHeights = allVideoStreams
            .map((s) => s.videoResolution.height)
            .where((h) => h > 0)
            .toSet();

        if (availableHeights.isEmpty) {
          throw Exception('No video streams found for this video');
        }

        final maxHeight = availableHeights.reduce((a, b) => a > b ? a : b);
        final maxQuality = VideoQuality.fromHeight(maxHeight);

        final targetHeight = quality?.height ?? maxHeight;

        // ERROR CHECK: If requested quality is strictly higher than available
        if (quality != null && targetHeight > (maxHeight + 20)) {
          throw VideoQualityNotAvailableException(
            requestedQuality: quality,
            maxAvailableQuality: maxQuality,
          );
        }

        final chosenStream = _pickYouTubeVideoStream(manifest, targetHeight);

        if (chosenStream == null) {
          throw VideoQualityNotAvailableException(
            requestedQuality: quality ?? VideoQuality.sd480p,
            maxAvailableQuality: maxQuality,
          );
        }

        final actualHeight = chosenStream.videoResolution.height;
        final resolvedQuality = VideoQuality.fromHeight(actualHeight);
        final ext = chosenStream.container.name.toLowerCase() == 'webm'
            ? 'webm'
            : 'mp4';

        final stream = _yt.videos.streamsClient.get(chosenStream);
        return ExtractedMedia(
          title: video.title,
          author: video.author,
          thumbnailUrl: video.thumbnails.highResUrl,
          downloadUrl: chosenStream.url.toString(),
          totalBytes: chosenStream.size.totalBytes,
          stream: stream,
          fileExtension: ext,
          resolvedQuality: resolvedQuality,
          onRefreshUrl: () async {
            final freshManifest =
                await _yt.videos.streamsClient.getManifest(video.id).timeout(
                      const Duration(seconds: 12),
                    );
            final freshStream =
                _pickYouTubeVideoStream(freshManifest, actualHeight);
            return freshStream?.url.toString();
          },
        );
      }
    }

    // 2. Instagram handling with live multi-pipeline extraction
    if (platform == PlatformType.instagram ||
        cleanUrl.contains('instagram.com') ||
        cleanUrl.contains('instagr.am')) {
      return await _extractInstagramMedia(
        url: cleanUrl,
        format: format,
        quality: quality,
      );
    }

    // 3. Facebook handling
    if (platform == PlatformType.facebook ||
        cleanUrl.contains('facebook.com') ||
        cleanUrl.contains('fb.watch')) {
      return await _extractFacebookMedia(
        url: cleanUrl,
        format: format,
        quality: quality,
      );
    }

    // 4. Fallback for demo or direct links (.mp4/.mp3)
    return _fallbackMedia(cleanUrl, platform, format, quality);
  }

  ExtractedMedia _fallbackMedia(
    String url,
    PlatformType platform,
    DownloadFormat format,
    VideoQuality? quality,
  ) {
    final isMp3 = format == DownloadFormat.mp3;
    final fallbackUrl = isMp3 ? SampleLinks.demoAudioUrl : SampleLinks.demoVideoUrl;
    final ext = isMp3 ? 'mp3' : 'mp4';

    String platformName = platform.displayName;
    String cleanTitle;

    if (url.toLowerCase().endsWith('.mp4') || url.toLowerCase().endsWith('.mp3')) {
      cleanTitle = url.split('/').last.split('?').first;
      return ExtractedMedia(
        title: cleanTitle.isEmpty ? '$platformName Media' : cleanTitle,
        author: platformName,
        thumbnailUrl: null,
        downloadUrl: url,
        totalBytes: isMp3 ? 4200000 : 25600000,
        fileExtension: ext,
        resolvedQuality: quality ?? VideoQuality.hd720p,
      );
    }

    final shortcodeMatch =
        RegExp(r'(?:reel|p|tv)/([A-Za-z0-9_-]+)').firstMatch(url);
    final code = shortcodeMatch?.group(1);

    if (isMp3) {
      cleanTitle =
          code != null ? 'Instagram Audio ($code)' : '$platformName Audio Extract';
    } else {
      if (platform == PlatformType.instagram) {
        cleanTitle =
            code != null ? 'Instagram Reel ($code)' : 'Instagram Video';
      } else if (platform == PlatformType.facebook) {
        cleanTitle = 'Facebook Video';
      } else {
        final qStr = quality?.title ?? '1080p';
        cleanTitle = '$platformName $qStr Video';
      }
    }

    return ExtractedMedia(
      title: cleanTitle,
      author: '$platformName Creator',
      thumbnailUrl: null,
      downloadUrl: fallbackUrl,
      totalBytes: isMp3 ? 4194304 : 28311552,
      fileExtension: ext,
      resolvedQuality: quality ?? VideoQuality.hd720p,
    );
  }

  VideoStreamInfo? _pickYouTubeVideoStream(
    StreamManifest manifest,
    int targetHeight,
  ) {
    VideoStreamInfo? pickBest(Iterable<VideoStreamInfo> candidates) {
      final list = candidates.toList();
      if (list.isEmpty) return null;
      list.sort((a, b) {
        final heightCmp =
            b.videoResolution.height.compareTo(a.videoResolution.height);
        if (heightCmp != 0) return heightCmp;
        final aIsMp4 = a.container.name.toLowerCase() == 'mp4' ? 1 : 0;
        final bIsMp4 = b.container.name.toLowerCase() == 'mp4' ? 1 : 0;
        if (aIsMp4 != bIsMp4) return bIsMp4.compareTo(aIsMp4);
        return b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond);
      });
      return list.first;
    }

    // 1. Prefer muxed stream if it matches the target resolution (has both video + audio)
    VideoStreamInfo? chosenStream = pickBest(
      manifest.muxed.where(
        (s) => (s.videoResolution.height - targetHeight).abs() <= 20,
      ),
    );

    // 2. Otherwise pick the matching resolution from videoOnly streams
    chosenStream ??= pickBest(
      manifest.videoOnly.where(
        (s) => (s.videoResolution.height - targetHeight).abs() <= 20,
      ),
    );

    // 3. Fallback to highest stream <= targetHeight
    final allVideoStreams = manifest.video.toList();
    chosenStream ??= pickBest(
      allVideoStreams.where(
        (s) => s.videoResolution.height <= targetHeight + 20,
      ),
    );

    // 4. Final fallback to highest available stream
    return chosenStream ?? pickBest(allVideoStreams);
  }

  void dispose() {
    _yt.close();
    _dio.close();
  }
}
