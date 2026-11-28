import '../../data/models/platform_type.dart';

class SampleLinks {
  static const Map<PlatformType, String> defaults = {
    PlatformType.youtube: 'https://www.youtube.com/watch?v=aqz-KE-bpKQ',
    PlatformType.shorts: 'https://www.youtube.com/shorts/50_4S2iQvE0',
    PlatformType.instagram: 'https://www.instagram.com/reel/C3b4c123456/',
    PlatformType.facebook: 'https://www.facebook.com/watch/?v=1020304050',
  };

  // Direct public verified media URLs (tested HTTP 200, fast CDN)
  static const String demoVideoUrl =
      'https://raw.githubusercontent.com/intel-iot-devkit/sample-videos/master/person-bicycle-car-detection.mp4';
  static const String demoVideoUrlBackup =
      'https://download.samplelib.com/mp4/sample-5s.mp4';
  static const String demoAudioUrl =
      'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3';

  static String forPlatform(PlatformType platform) {
    return defaults[platform] ?? '';
  }
}
