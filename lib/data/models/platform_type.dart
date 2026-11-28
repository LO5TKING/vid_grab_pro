import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../core/constants/app_colors.dart';

enum PlatformType {
  youtube,
  shorts,
  instagram,
  facebook;

  String get displayName {
    switch (this) {
      case PlatformType.youtube:
        return 'YouTube';
      case PlatformType.shorts:
        return 'Shorts';
      case PlatformType.instagram:
        return 'Instagram';
      case PlatformType.facebook:
        return 'Facebook';
    }
  }

  String get inputPlaceholder {
    switch (this) {
      case PlatformType.youtube:
        return 'Paste youtube URL here...';
      case PlatformType.shorts:
        return 'Paste shorts URL here...';
      case PlatformType.instagram:
        return 'Paste instagram URL here...';
      case PlatformType.facebook:
        return 'Paste facebook URL here...';
    }
  }

  FaIconData get icon {
    switch (this) {
      case PlatformType.youtube:
        return FontAwesomeIcons.youtube;
      case PlatformType.shorts:
        return FontAwesomeIcons.circlePlay;
      case PlatformType.instagram:
        return FontAwesomeIcons.instagram;
      case PlatformType.facebook:
        return FontAwesomeIcons.facebookF;
    }
  }

  List<Color> get gradient {
    switch (this) {
      case PlatformType.youtube:
        return AppColors.youtubeGradient;
      case PlatformType.shorts:
        return AppColors.shortsGradient;
      case PlatformType.instagram:
        return AppColors.instagramGradient;
      case PlatformType.facebook:
        return AppColors.facebookGradient;
    }
  }

  Color get primaryColor {
    return gradient.first;
  }

  static PlatformType? detectFromUrl(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('youtube.com/shorts') || lower.contains('youtu.be') && lower.contains('shorts')) {
      return PlatformType.shorts;
    } else if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      return PlatformType.youtube;
    } else if (lower.contains('instagram.com') || lower.contains('instagr.am')) {
      return PlatformType.instagram;
    } else if (lower.contains('facebook.com') || lower.contains('fb.watch') || lower.contains('fb.com')) {
      return PlatformType.facebook;
    }
    return null;
  }
}
