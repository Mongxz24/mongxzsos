import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double radius;
  final IconData? fallbackIcon; // mis. ikon grup

  const UserAvatar({
    super.key,
    required this.photoUrl,
    required this.name,
    this.radius = 24,
    this.fallbackIcon,
  });

  String get _initial {
    final t = name.trim();
    if (t.isEmpty) return '?';
    return String.fromCharCode(t.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryLight,
      backgroundImage: hasPhoto ? CachedNetworkImageProvider(photoUrl!) : null,
      child: hasPhoto
          ? null
          : (fallbackIcon != null
              ? Icon(fallbackIcon, color: AppColors.primaryDark, size: radius)
              : Text(
                  _initial,
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.bold,
                    fontSize: radius * 0.8,
                  ),
                )),
    );
  }
}
