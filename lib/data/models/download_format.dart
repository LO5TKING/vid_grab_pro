enum DownloadFormat {
  video,
  mp3;

  String get label {
    switch (this) {
      case DownloadFormat.video:
        return 'Video';
      case DownloadFormat.mp3:
        return 'MP3 Audio';
    }
  }
}
