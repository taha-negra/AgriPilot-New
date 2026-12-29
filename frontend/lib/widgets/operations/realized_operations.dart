import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../state/parcel_shape_book.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/crop_colors.dart';
import '../../utils/format_helpers.dart';
import '../../utils/french_text.dart';
import '../agri_panel.dart';
import '../calendar/month_grid.dart';
import '../parcel_plan/parcel_thumbnail.dart';
import '../../theme/app_spacing.dart';

/// Opération réalisée, telle que renvoyée par le serveur.
typedef OperationData = Map<String, dynamic>;

String? _text(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}

extension on OperationData {
  String get name => withAccents(
    _text(this['type_operation'] ?? this['type_detaille']) ?? 'Opération',
  );
  String? get parcel => _text(this['nom_parcelle']);
  DateTime? get date => DateTime.tryParse(_text(this['date_operation']) ?? '');
  double? get cost => double.tryParse('${this['cout_total_operation']}');
  String? get crop =>
      _text(this['culture'] ?? this['culture_snapshot']) ??
      ParcelShapeBook.instance.find(name: parcel)?.crop;
}

double _totalCost(Iterable<OperationData> operations) =>
    operations.fold(0, (sum, operation) => sum + (operation.cost ?? 0));

/// Historique des opérations, la plus récente en haut, un panneau par mois.
class OperationHistoryList extends StatelessWidget {
  const OperationHistoryList({
    super.key,
    required this.operations,
    required this.onEdit,
    required this.onDelete,
  });

  final List<OperationData> operations;
  final ValueChanged<OperationData> onEdit;
  final ValueChanged<OperationData> onDelete;

  @override
  Widget build(BuildContext context) {
    final sorted = [...operations]
      ..sort((a, b) {
        final left = a.date;
        final right = b.date;
        if (left == null || right == null) {
          return left == right ? 0 : (left == null ? 1 : -1);
        }
        return right.compareTo(left);
      });
    final months = <String, List<OperationData>>{};
    for (final operation in sorted) {
      final date = operation.date;
      months
          .putIfAbsent(date == null ? 'Sans date' : monthLabel(date), () => [])
          .add(operation);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        for (final MapEntry(key: month, value: items) in months.entries) ...[
          AgriPanelTitle(
            month,
            detail: formatMoney(_totalCost(items), decimals: 0),
          ),
          _OperationPanel(
            operations: items,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Mois de travail : chaque opération est un trait à la couleur de sa culture.
class OperationCalendar extends StatefulWidget {
  const OperationCalendar({
    super.key,
    required this.month,
    required this.operations,
    required this.onPrevious,
    required this.onNext,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime month;
  final List<OperationData> operations;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<OperationData> onEdit;
  final ValueChanged<OperationData> onDelete;

  @override
  State<OperationCalendar> createState() => _OperationCalendarState();
}

class _OperationCalendarState extends State<OperationCalendar> {
  int? _pickedDay;

  @override
  void didUpdateWidget(OperationCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameMonth(oldWidget.month, widget.month) ||
        !listEquals(oldWidget.operations, widget.operations)) {
      _pickedDay = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final byDay = <int, List<OperationData>>{};
    for (final operation in widget.operations) {
      final date = operation.date;
      if (date == null || !DateUtils.isSameMonth(date, month)) continue;
      byDay.putIfAbsent(date.day, () => []).add(operation);
    }
    final operations = [for (final items in byDay.values) ...items];
    final today = DateTime.now();
    final activeDays = byDay.keys.toList()..sort();
    final day =
        _pickedDay ??
        activeDays.firstOrNull ??
        (DateUtils.isSameMonth(today, month) ? today.day : 1);
    final dayOperations = byDay[day] ?? const <OperationData>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        AgriPanel(
          children: [
            MonthHeader(
              month: month,
              onPrevious: widget.onPrevious,
              onNext: widget.onNext,
            ),
            _MonthSummary(operations: operations, workedDays: byDay.length),
            MonthGrid(
              month: month,
              marks: {
                for (final MapEntry(key: day, value: items) in byDay.entries)
                  day: [
                    for (final item in items) CropColors.of(item.crop).color,
                  ],
              },
              itemName: 'opération',
              selectedDay: day,
              today: today,
              onSelect: (day) => setState(() => _pickedDay = day),
            ),
            if (operations.isNotEmpty)
              MonthLegend(
                entries: {
                  for (final operation in operations)
                    operation.crop ?? 'Sans culture connue': CropColors.of(
                      operation.crop,
                    ).color,
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        AgriPanelTitle(
          dayLabel(DateTime(month.year, month.month, day)),
          detail: dayOperations.isEmpty
              ? null
              : countLabel(dayOperations.length, 'opération'),
        ),
        if (dayOperations.isEmpty)
          const AgriPanel(
            children: [
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Aucune opération ce jour. Les jours travaillés portent un trait de couleur.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            ],
          )
        else
          _OperationPanel(
            operations: dayOperations,
            showDate: false,
            onEdit: widget.onEdit,
            onDelete: widget.onDelete,
          ),
      ],
    );
  }
}

class _MonthSummary extends StatelessWidget {
  const _MonthSummary({required this.operations, required this.workedDays});

  final List<OperationData> operations;
  final int workedDays;

  @override
  Widget build(BuildContext context) {
    final parcels = {for (final operation in operations) ?operation.parcel};
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: operations.isEmpty
          ? const Text(
              'Aucune opération enregistrée ce mois-ci.',
              style: AppTextStyles.bodyMedium,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Coût du mois', style: AppTextStyles.titleSmall),
                const SizedBox(height: 2),
                Text(
                  formatMoney(_totalCost(operations), decimals: 0),
                  style: AppTextStyles.figure.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    countLabel(operations.length, 'opération'),
                    countLabel(parcels.length, 'parcelle'),
                    countLabel(
                      workedDays,
                      'jour travaillé',
                      'jours travaillés',
                    ),
                  ].join(', '),
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
    );
  }
}

class _OperationPanel extends StatelessWidget {
  const _OperationPanel({
    required this.operations,
    required this.onEdit,
    required this.onDelete,
    this.showDate = true,
  });

  final List<OperationData> operations;
  final ValueChanged<OperationData> onEdit;
  final ValueChanged<OperationData> onDelete;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      dividerIndent: 72,
      children: [
        for (final operation in operations)
          _OperationRow(
            operation: operation,
            showDate: showDate,
            onEdit: () => onEdit(operation),
            onDelete: () => onDelete(operation),
          ),
      ],
    );
  }
}

class _OperationRow extends StatelessWidget {
  const _OperationRow({
    required this.operation,
    required this.showDate,
    required this.onEdit,
    required this.onDelete,
  });

  final OperationData operation;
  final bool showDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cost = operation.cost;
    final date = operation.date;
    final wide = MediaQuery.sizeOf(context).width >= AppSpacing.wideLayout;
    final amount = cost == null
        ? null
        : Text(
            cost == 0 ? 'Sans coût' : formatMoney(cost),
            style: cost == 0
                ? AppTextStyles.bodySmall
                : AppTextStyles.figure.copyWith(fontSize: 15),
          );
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            ParcelThumbnail(parcelName: operation.parcel, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(operation.name, style: AppTextStyles.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    [
                      operation.parcel ?? 'Parcelle non renseignée',
                      if (showDate && date != null) formatDateTimeFr(date),
                    ].join(', '),
                    style: AppTextStyles.bodySmall,
                  ),
                  if (amount != null && !wide) ...[
                    const SizedBox(height: 3),
                    amount,
                  ],
                ],
              ),
            ),
            if (amount != null && wide) ...[
              const SizedBox(width: 16),
              amount,
              const SizedBox(width: 8),
            ],
            PopupMenuButton<VoidCallback>(
              tooltip: 'Modifier ou supprimer',
              icon: const Icon(Icons.more_vert, color: AppColors.primaryDark),
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(value: onEdit, child: const Text('Modifier')),
                PopupMenuItem(
                  value: onDelete,
                  child: const Text(
                    'Supprimer',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
