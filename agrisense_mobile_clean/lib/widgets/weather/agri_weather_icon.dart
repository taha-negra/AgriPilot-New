import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class AgriWeatherIcon extends StatelessWidget {
  const AgriWeatherIcon({
    super.key,
    required this.code,
    this.dateTime,
    this.isDay,
    this.size = 44,
    this.compact = false,
    this.onDarkBackground = false,
  });

  final int? code;
  final DateTime? dateTime;
  final bool? isDay;
  final double size;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const t = 0.0;
    final type = _weatherVisualType(code, dateTime, isDay);
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: switch (type) {
          _WeatherVisualType.clearDay => _ClearDayIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.clearNight => _ClearNightIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.rain => _RainIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.storm => _StormIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.fog => _FogIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.snow => _SnowIcon(
            size: size,
            t: t,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
          _WeatherVisualType.cloud => _CloudIcon(
            // Code 3 : ciel couvert, rien ne dépasse du nuage.
            hidden: code == null || code == 3,
            daylight: _isDayWeather(dateTime, isDay),
            size: size,
            compact: compact,
            onDarkBackground: onDarkBackground,
          ),
        },
      ),
    );
  }
}

enum _WeatherVisualType { clearDay, clearNight, cloud, rain, storm, fog, snow }

_WeatherVisualType _weatherVisualType(
  int? code,
  DateTime? dateTime,
  bool? isDay,
) {
  final daylight = _isDayWeather(dateTime, isDay);
  if (code == 0) {
    return daylight
        ? _WeatherVisualType.clearDay
        : _WeatherVisualType.clearNight;
  }
  if ([45, 48].contains(code)) return _WeatherVisualType.fog;
  if ([71, 73, 75, 77, 85, 86].contains(code)) return _WeatherVisualType.snow;
  if ([95, 96, 99].contains(code)) return _WeatherVisualType.storm;
  if ([51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82].contains(code)) {
    return _WeatherVisualType.rain;
  }
  return _WeatherVisualType.cloud;
}

bool _isDayWeather(DateTime? dateTime, bool? explicitIsDay) {
  if (explicitIsDay != null) return explicitIsDay;
  final localDate = dateTime?.toLocal();
  if (localDate == null) return true;
  return localDate.hour >= 6 && localDate.hour < 20;
}

class _ClearDayIcon extends StatelessWidget {
  const _ClearDayIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const pulse = 1.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: 0,
          child: Icon(
            Icons.wb_sunny_rounded,
            color: const Color(0xFFFFC83D).withValues(alpha: 0.35),
            size: size * 0.95,
          ),
        ),
        Transform.scale(
          scale: pulse,
          child: Icon(
            Icons.wb_sunny_rounded,
            color: const Color(0xFFFFC83D),
            size: size * (compact ? 0.72 : 0.78),
            shadows: _softShadow(onDarkBackground),
          ),
        ),
      ],
    );
  }
}

class _ClearNightIcon extends StatelessWidget {
  const _ClearNightIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const dy = 0.0;
    return Stack(
      children: [
        Positioned(
          right: size * 0.18,
          top: size * 0.16 + dy,
          child: Icon(
            Icons.nightlight_round,
            color: onDarkBackground
                ? const Color(0xFFEAF0FF)
                : const Color(0xFF5368C7),
            size: size * (compact ? 0.55 : 0.68),
            shadows: _softShadow(onDarkBackground),
          ),
        ),
        Positioned(
          left: size * 0.2,
          top: size * 0.18,
          child: Opacity(
            opacity: 0.45,
            child: Icon(
              Icons.star_rounded,
              color: onDarkBackground ? Colors.white : const Color(0xFF8DA0FF),
              size: size * 0.18,
            ),
          ),
        ),
      ],
    );
  }
}

class _CloudIcon extends StatelessWidget {
  const _CloudIcon({
    required this.hidden,
    required this.daylight,
    required this.size,
    required this.compact,
    required this.onDarkBackground,
  });

  /// Le soleil ou la lune ne se voit pas.
  final bool hidden;
  final bool daylight;
  final double size;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const dx = 0.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (!hidden)
          Positioned(
            right: size * 0.1,
            top: size * 0.12,
            child: Icon(
              daylight ? Icons.wb_sunny_rounded : Icons.nightlight_round,
              color: daylight
                  ? const Color(0xFFFFC83D).withValues(alpha: 0.75)
                  : onDarkBackground
                  ? const Color(0xFFEAF0FF)
                  : const Color(0xFF5368C7),
              size: size * (compact ? 0.34 : 0.42),
            ),
          ),
        Transform.translate(
          offset: Offset(dx, size * 0.03),
          child: Icon(
            Icons.cloud_rounded,
            color: onDarkBackground
                ? const Color(0xFFF6FAF5)
                : const Color(0xFFB8C8C2),
            size: size * (compact ? 0.66 : 0.76),
            shadows: _softShadow(onDarkBackground),
          ),
        ),
      ],
    );
  }
}

class _RainIcon extends StatelessWidget {
  const _RainIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const cloudDx = 0.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: Offset(cloudDx, -size * 0.08),
          child: Icon(
            Icons.cloud_rounded,
            color: onDarkBackground
                ? const Color(0xFFF4F8FA)
                : const Color(0xFF9FB3BC),
            size: size * (compact ? 0.65 : 0.74),
            shadows: _softShadow(onDarkBackground),
          ),
        ),
        _FallingDrop(size: size, t: t, left: 0.31, delay: 0),
        _FallingDrop(size: size, t: t, left: 0.5, delay: 0.33),
        _FallingDrop(size: size, t: t, left: 0.68, delay: 0.66),
      ],
    );
  }
}

class _StormIcon extends StatelessWidget {
  const _StormIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const flash = 0.82;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.cloud_rounded,
          color: onDarkBackground
              ? const Color(0xFFF2F4FA)
              : const Color(0xFF96A1AD),
          size: size * (compact ? 0.66 : 0.76),
          shadows: _softShadow(onDarkBackground),
        ),
        Positioned(
          top: size * 0.45,
          child: Opacity(
            opacity: flash,
            child: Icon(
              Icons.flash_on_rounded,
              color: const Color(0xFFFFCF3B),
              size: size * (compact ? 0.34 : 0.42),
              shadows: _softShadow(onDarkBackground),
            ),
          ),
        ),
      ],
    );
  }
}

class _FogIcon extends StatelessWidget {
  const _FogIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const dx = 0.0;
    final color = onDarkBackground
        ? const Color(0xFFEFF6F2)
        : const Color(0xFF8DA09A);
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: Offset(dx * 0.45, -size * 0.04),
          child: Icon(
            Icons.cloud_rounded,
            color: color.withValues(alpha: 0.88),
            size: size * 0.62,
          ),
        ),
        Transform.translate(
          offset: Offset(dx, size * 0.22),
          child: Icon(
            Icons.drag_handle_rounded,
            color: color,
            size: size * 0.58,
          ),
        ),
        Transform.translate(
          offset: Offset(-dx, size * 0.35),
          child: Icon(
            Icons.drag_handle_rounded,
            color: color.withValues(alpha: 0.68),
            size: size * 0.5,
          ),
        ),
      ],
    );
  }
}

class _SnowIcon extends StatelessWidget {
  const _SnowIcon({
    required this.size,
    required this.t,
    required this.compact,
    required this.onDarkBackground,
  });

  final double size;
  final double t;
  final bool compact;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    const rotation = 0.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.cloud_rounded,
          color: onDarkBackground
              ? const Color(0xFFF6FAFF)
              : const Color(0xFFA9BAC4),
          size: size * 0.68,
          shadows: _softShadow(onDarkBackground),
        ),
        Positioned(
          top: size * 0.48,
          child: Transform.rotate(
            angle: rotation,
            child: Icon(
              Icons.ac_unit_rounded,
              color: AppColors.sky,
              size: size * 0.28,
            ),
          ),
        ),
      ],
    );
  }
}

class _FallingDrop extends StatelessWidget {
  const _FallingDrop({
    required this.size,
    required this.t,
    required this.left,
    required this.delay,
  });

  final double size;
  final double t;
  final double left;
  final double delay;

  @override
  Widget build(BuildContext context) {
    final progress = (t + delay) % 1;
    final top = size * (0.44 + progress * 0.22);
    final opacity = 1 - (progress * 0.7);
    return Positioned(
      left: size * left,
      top: top,
      child: Opacity(
        opacity: opacity.clamp(0.25, 1),
        child: Icon(
          Icons.water_drop_rounded,
          color: AppColors.sky,
          size: size * 0.16,
        ),
      ),
    );
  }
}

List<Shadow> _softShadow(bool enabled) {
  if (!enabled) return const <Shadow>[];
  return [
    Shadow(
      color: Colors.black.withValues(alpha: 0.22),
      blurRadius: 8,
      offset: const Offset(0, 4),
    ),
  ];
}
