import 'video_quality.dart';

class VideoQualityNotAvailableException implements Exception {
  final VideoQuality requestedQuality;
  final VideoQuality maxAvailableQuality;
  final String message;

  VideoQualityNotAvailableException({
    required this.requestedQuality,
    required this.maxAvailableQuality,
  }) : message =
            'Requested quality (${requestedQuality.title}) is not available. The best quality available for this video is ${maxAvailableQuality.title}.';

  @override
  String toString() => message;
}
