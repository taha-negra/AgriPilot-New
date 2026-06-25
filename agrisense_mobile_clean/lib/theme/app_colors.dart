import 'package:flutter/material.dart';

class AppColors {
  // Palette agricole principale
  static const primary = Color(0xFF2E7D32);
  static const primaryDark = Color(0xFF1B4D2B);
  static const primaryLight = Color(0xFFEAF5E7);
  static const primaryMedium = Color(0xFF79B45D);

  // Neutres chauds, proches d'une interface terrain
  static const text = Color(0xFF17211B);
  static const textSecondary = Color(0xFF526257);
  static const muted = Color(0xFF6B7A6E);
  static const disabled = Color(0xFFB8C2B8);
  static const border = Color(0xFFDDE8DA);
  static const surface = Color(0xFFF7FAF3);
  static const background = Color(0xFFF1F6EA);
  static const scaffoldBackground = Color(0xFFF7FCFA);

  // backward compat
  static const fieldBorder = border;
  static const fieldFill = surface;
  static const white = Color(0xFFFFFFFF);

  // Overlay & utility aliases
  static const overlayDark = Color(0x1A000000);
  static const overlayLight = Color(0x0DFFFFFF);
  static const divider = border;

  // Gradient presets
  static const gradientPrimary = [primaryDark, primary];
  static const gradientAgritech = [primaryDark, leaf];
  static const gradientSunset = [earth, wheat];

  // Semantiques
  static const success = Color(0xFF2E7D32);
  static const successLight = Color(0xFFD1FAE5);
  static const warning = Color(0xFFD98A1B);
  static const warningLight = Color(0xFFFFF2D9);
  static const error = Color(0xFFD94A38);
  static const errorLight = Color(0xFFFEE2E2);
  static const info = Color(0xFF2F80C9);
  static const infoLight = Color(0xFFDCEEFF);

  // Accents thematiques agricoles
  static const earth = Color(0xFF9B6A3D);
  static const earthLight = Color(0xFFF1E3D2);
  static const sky = Color(0xFF4EA3D8);
  static const skyLight = Color(0xFFE4F4FC);
  static const wheat = Color(0xFFD6A73C);
  static const wheatLight = Color(0xFFFFF4C7);
  static const leaf = Color(0xFF5F9F3E);
  static const field = Color(0xFFB8C96A);
  static const soil = Color(0xFF7A5433);
}
