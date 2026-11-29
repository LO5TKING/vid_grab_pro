enum VideoQuality {
  uhd4k('4K', 'Best', 2160, false),
  fhd1080p('1080p', 'HD', 1080, true),
  hd720p('720p', null, 720, false),
  sd480p('480p', null, 480, false),
  sd360p('360p', null, 360, false);

  final String title;
  final String? subtitle;
  final int height;
  final bool hasSparkle;

  const VideoQuality(this.title, this.subtitle, this.height, this.hasSparkle);

  String get buttonLabel {
    return 'Download $title video with best quality';
  }

  static const List<VideoQuality> defaultQualities = [
    VideoQuality.uhd4k,
    VideoQuality.fhd1080p,
    VideoQuality.hd720p,
    VideoQuality.sd480p,
  ];

  static VideoQuality fromHeight(int height) {
    if (height >= 2160) return VideoQuality.uhd4k;
    if (height >= 1080) return VideoQuality.fhd1080p;
    if (height >= 720) return VideoQuality.hd720p;
    if (height >= 480) return VideoQuality.sd480p;
    return VideoQuality.sd360p;
  }

  /// Maps a stream's short-side dimension (handling 16:9, 2:1, and vertical
  /// aspect ratios) to the corresponding [VideoQuality] tier.
  static VideoQuality fromResolution(int width, int height) {
    final shortSide = (width > 0 && height > 0)
        ? (width < height ? width : height)
        : (height > 0 ? height : width);
    if (shortSide >= 1800) return VideoQuality.uhd4k;
    if (shortSide >= 900) return VideoQuality.fhd1080p;
    if (shortSide >= 600) return VideoQuality.hd720p;
    if (shortSide >= 400) return VideoQuality.sd480p;
    return VideoQuality.sd360p;
  }
}
