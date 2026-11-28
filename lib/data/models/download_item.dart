import 'package:equatable/equatable.dart';
import 'download_format.dart';
import 'platform_type.dart';
import 'video_quality.dart';

enum DownloadStatus {
  idle,
  fetchingInfo,
  downloading,
  paused,
  completed,
  failed,
  cancelled;

  bool get isActive => this == DownloadStatus.downloading || this == DownloadStatus.fetchingInfo;
  bool get isDone => this == DownloadStatus.completed;
}

class DownloadTask extends Equatable {
  final String id;
  final String url;
  final String title;
  final String? author;
  final String? thumbnailUrl;
  final DownloadFormat format;
  final PlatformType platform;
  final VideoQuality? quality;
  final DownloadStatus status;
  final double progress; // 0.0 to 1.0
  final int receivedBytes;
  final int totalBytes;
  final String speed; // e.g. "3.2 MB/s"
  final String? filePath;
  final String? errorMessage;
  final DateTime createdAt;

  const DownloadTask({
    required this.id,
    required this.url,
    required this.title,
    this.author,
    this.thumbnailUrl,
    required this.format,
    required this.platform,
    this.quality,
    required this.status,
    this.progress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.speed = '',
    this.filePath,
    this.errorMessage,
    required this.createdAt,
  });

  DownloadTask copyWith({
    String? id,
    String? url,
    String? title,
    String? author,
    String? thumbnailUrl,
    DownloadFormat? format,
    PlatformType? platform,
    VideoQuality? quality,
    DownloadStatus? status,
    double? progress,
    int? receivedBytes,
    int? totalBytes,
    String? speed,
    String? filePath,
    String? errorMessage,
    DateTime? createdAt,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      author: author ?? this.author,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      format: format ?? this.format,
      platform: platform ?? this.platform,
      quality: quality ?? this.quality,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speed: speed ?? this.speed,
      filePath: filePath ?? this.filePath,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        url,
        title,
        author,
        thumbnailUrl,
        format,
        platform,
        quality,
        status,
        progress,
        receivedBytes,
        totalBytes,
        speed,
        filePath,
        errorMessage,
        createdAt,
      ];
}
