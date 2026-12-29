import 'dart:convert';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Photo d'un ouvrier, ou ses initiales.
class WorkerAvatar extends StatelessWidget {
  const WorkerAvatar({
    super.key,
    required this.photoUrl,
    required this.name,
    this.size = 40,
  });

  final String? photoUrl;
  final String name;
  final double size;

  String get _initials => name
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join();

  static ImageProvider? _image(String? url) {
    if (url == null || url.isEmpty) return null;
    if (!url.startsWith('data:')) return NetworkImage(url);
    try {
      return MemoryImage(base64Decode(url.substring(url.indexOf(',') + 1)));
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image(photoUrl);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.primaryLight,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: _initials.isEmpty
          ? Icon(
              Icons.person_outline,
              color: AppColors.primary,
              size: size * 0.5,
            )
          : Text(
              _initials,
              style: AppTextStyles.titleMedium.copyWith(
                color: AppColors.primary,
                fontSize: size * 0.36,
              ),
            ),
    );
  }
}
