import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_notice.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';

/// Illustration du suivi par capteurs : toutes les valeurs sont inventées et
/// écrites ici. La page ne joint aucun service.
class SensorsScreen extends StatelessWidget {
  const SensorsScreen({super.key});

  static const _others = [
    ('Température du sol', '19,4 °C'),
    ('Température de l’air', '24,1 °C'),
    ('Humidité de l’air', '58 %'),
    ('Pluie du jour', '0 mm'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            const AgriAppBar(title: 'Capteurs'),
            Expanded(
              child: ListView(
                padding: AppSpacing.page,
                children: [
                  const AgriNotice(
                    'Ces valeurs sont inventées : elles montrent à quoi ressemblerait le suivi d’une parcelle. Aucun capteur n’est relié à ENA-AgriPilot.',
                    title: 'Page d’illustration',
                  ),
                  const SizedBox(height: 28),
                  AgriSplit(
                    gap: 28,
                    main: const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AgriPanelTitle('Humidité du sol', detail: 'Exemple'),
                        AgriPanel(children: [_SoilMoisture()]),
                      ],
                    ),
                    side: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AgriPanelTitle(
                          'Autres mesures',
                          detail: 'Exemple',
                        ),
                        AgriPanel(
                          children: [
                            for (final (name, value) in _others)
                              AgriValueRow(name, value),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoilMoisture extends StatelessWidget {
  const _SoilMoisture();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('25 %', style: AppTextStyles.displayLarge),
          const SizedBox(height: 2),
          const Text(
            'À 20 cm de profondeur, dans une parcelle de tomate',
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: 20),
          Semantics(
            image: true,
            label:
                'Exemple : l’humidité du sol baisse de 31 à 21 % du lundi au jeudi, remonte à 33 % après l’arrosage, puis redescend à 25 % le dimanche.',
            child: SizedBox(
              height: 220,
              child: CustomPaint(
                painter: _MoisturePainter(MediaQuery.textScalerOf(context)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Jeudi, l’humidité passe sous le seuil : l’arrosage la fait remonter.',
            style: AppTextStyles.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Courbe d'une semaine, avec le seuil sous lequel il faut arroser.
class _MoisturePainter extends CustomPainter {
  const _MoisturePainter(this.textScaler);

  final TextScaler textScaler;

  static const _days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

  /// Quatre valeurs par jour.
  static const _values = [
    ...[30.5, 30.0, 29.1, 28.4],
    ...[28.0, 27.5, 26.5, 25.8],
    ...[25.4, 24.9, 23.9, 23.1],
    ...[22.8, 22.1, 21.3, 33.0],
    ...[32.4, 31.9, 30.8, 30.0],
    ...[29.6, 29.1, 28.1, 27.4],
    ...[27.0, 26.5, 25.6, 25.0],
  ];
  static const _lowest = 15.0;
  static const _highest = 35.0;
  static const _threshold = 22.0;

  TextPainter _text(String text, Color color) => TextPainter(
    text: TextSpan(
      text: text,
      style: AppTextStyles.labelSmall.copyWith(color: color),
    ),
    textScaler: textScaler.clamp(maxScaleFactor: 1.3),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = [
      for (final value in [15, 25, 35])
        (value.toDouble(), _text('$value %', AppColors.muted)),
    ];
    final left = scale.last.$2.width + 10;
    final labelHeight = scale.last.$2.height;
    final plot = Rect.fromLTRB(
      left,
      labelHeight / 2,
      size.width - 5,
      size.height - labelHeight - 10,
    );
    double y(double value) =>
        plot.bottom - plot.height * (value - _lowest) / (_highest - _lowest);
    double x(int index) =>
        plot.left + plot.width * index / (_values.length - 1);

    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (final (value, label) in scale) {
      canvas.drawLine(
        Offset(plot.left, y(value)),
        Offset(plot.right, y(value)),
        grid,
      );
      label.paint(canvas, Offset(0, y(value) - label.height / 2));
    }
    final dayWidth = plot.width / _days.length;
    for (final (index, day) in _days.indexed) {
      final label = _text(day, AppColors.muted);
      label.paint(
        canvas,
        Offset(
          plot.left + dayWidth * (index + 0.5) - label.width / 2,
          size.height - label.height,
        ),
      );
    }

    final line = Path()..moveTo(x(0), y(_values.first));
    for (var index = 1; index < _values.length; index += 1) {
      line.lineTo(x(index), y(_values[index]));
    }
    final area = Path.from(line)
      ..lineTo(plot.right, plot.bottom)
      ..lineTo(plot.left, plot.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()..color = AppColors.sky.withValues(alpha: 0.1),
    );

    final threshold = Paint()
      ..color = AppColors.warning
      ..strokeWidth = 1.5;
    for (var start = plot.left; start < plot.right; start += 9) {
      canvas.drawLine(
        Offset(start, y(_threshold)),
        Offset((start + 5).clamp(start, plot.right), y(_threshold)),
        threshold,
      );
    }
    _text(
      'Seuil d’arrosage',
      AppColors.warning,
    ).paint(canvas, Offset(plot.left + 6, y(_threshold) + 5));

    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.sky
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final now = Offset(x(_values.length - 1), y(_values.last));
    canvas
      ..drawCircle(now, 6, Paint()..color = AppColors.white)
      ..drawCircle(now, 4, Paint()..color = AppColors.sky);
  }

  @override
  bool shouldRepaint(_MoisturePainter oldDelegate) =>
      oldDelegate.textScaler != textScaler;
}
