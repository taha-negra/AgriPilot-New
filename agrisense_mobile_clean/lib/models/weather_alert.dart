import '../utils/french_text.dart';

class WeatherAlert {
  const WeatherAlert({
    required this.id,
    required this.source,
    required this.type,
    required this.severity,
    required this.title,
    required this.description,
    required this.agriculturalAdvice,
    required this.startsAt,
    required this.endsAt,
    required this.tags,
  });

  final String id;
  final String source;
  final String type;
  final String severity;
  final String title;
  final String description;
  final String agriculturalAdvice;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final List<String> tags;

  bool get isDanger => severity == 'danger';
  bool get isWarning => severity == 'warning';

  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return WeatherAlert(
      id: _text(json['id'], fallback: 'weather-alert'),
      source: _text(json['source'], fallback: 'agrisense'),
      type: _text(json['type'], fallback: 'meteo'),
      severity: _text(json['severite'] ?? json['severity'], fallback: 'info'),
      title: _text(json['titre'] ?? json['title'], fallback: 'Alerte météo'),
      description: withFrenchNumbers(_text(json['description'], fallback: '')),
      agriculturalAdvice: _text(
        json['conseil_agricole'] ?? json['agricultural_advice'],
        fallback: '',
      ),
      startsAt: _date(json['debut'] ?? json['start']),
      endsAt: _date(json['fin'] ?? json['end']),
      tags: rawTags is List
          ? rawTags.map((item) => '$item'.trim()).where((item) {
              return item.isNotEmpty && item != 'null';
            }).toList()
          : const [],
    );
  }

  static String _text(dynamic value, {required String fallback}) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        (value * 1000).round(),
        isUtc: true,
      ).toLocal();
    }
    return DateTime.tryParse('$value')?.toLocal();
  }
}
