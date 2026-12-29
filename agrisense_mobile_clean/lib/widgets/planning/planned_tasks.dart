import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../agri_panel.dart';
import '../agri_status_badge.dart';
import '../agri_task_row.dart';
import '../calendar/month_grid.dart';
import '../task_status.dart';

/// Tâche du calendrier prévisionnel, prête à afficher.
@immutable
class PlannedTask {
  const PlannedTask({
    required this.id,
    required this.title,
    required this.category,
    required this.icon,
    required this.date,
    this.isDone = false,
    this.windowStart,
    this.windowEnd,
    this.description = '',
    this.doneOn,
    this.isOutsideWindow = false,
  });

  final String id;
  final String title;
  final String category;
  final IconData icon;
  final DateTime date;
  final bool isDone;

  /// Période conseillée, quand elle dure plus d'un jour.
  final DateTime? windowStart;
  final DateTime? windowEnd;

  final String description;
  final DateTime? doneOn;
  final bool isOutsideWindow;

  TaskStatus get status => TaskStatus.of(date, isDone: isDone);

  /// Jour du calendrier : celui de la réalisation dès que la tâche est faite.
  DateTime get day => isDone ? doneOn ?? date : date;

  String get when {
    if (isDone) {
      return doneOn == null
          ? 'Terminée, prévue le ${longDate(date)}'
          : 'Terminée le ${longDate(doneOn!)}';
    }
    final start = windowStart;
    final end = windowEnd;
    return start == null || end == null
        ? 'Prévue le ${longDate(date)}'
        : 'Prévue ${periodLabel(start, end)}';
  }
}

/// Les tâches d'une parcelle : celles qui restent, puis celles déjà faites.
class PlannedTaskList extends StatefulWidget {
  const PlannedTaskList({
    super.key,
    required this.tasks,
    required this.onOpen,
    this.onRealize,
    this.onModify,
    this.onCancel,
  });

  /// En dessous, la liste se lit d'un coup d'œil et se passe de recherche.
  static const _searchFrom = 6;

  final List<PlannedTask> tasks;
  final ValueChanged<PlannedTask> onOpen;

  /// Sans ces actions, la liste est un simple aperçu.
  final ValueChanged<PlannedTask>? onRealize;
  final ValueChanged<PlannedTask>? onModify;
  final ValueChanged<PlannedTask>? onCancel;

  @override
  State<PlannedTaskList> createState() => _PlannedTaskListState();
}

class _PlannedTaskListState extends State<PlannedTaskList> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(PlannedTask task) {
    final query = _searchable(_search.text);
    return query.isEmpty ||
        _searchable(
          '${task.title} ${task.category} ${task.description}',
        ).contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.tasks]..sort((a, b) => a.day.compareTo(b.day));
    final found = sorted.where(_matches);
    final pending = found.where((task) => !task.isDone).toList();
    final done = found.where((task) => task.isDone).toList();
    final isSearching = _search.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sorted.length >= PlannedTaskList._searchFrom) ...[
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Rechercher une tâche',
              prefixIcon: const Icon(Icons.search, size: 22),
              suffixIcon: isSearching
                  ? IconButton(
                      tooltip: 'Effacer la recherche',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => setState(_search.clear),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (pending.isEmpty && done.isEmpty)
          _MessagePanel('Aucune tâche ne correspond à « ${_search.text} ».')
        else ...[
          if (pending.isNotEmpty || !isSearching) ...[
            AgriPanelTitle(
              'À faire',
              detail: pending.isEmpty
                  ? null
                  : countLabel(pending.length, 'tâche'),
            ),
            if (pending.isEmpty)
              const _MessagePanel(
                'Tout est fait. Les nouvelles tâches de la parcelle apparaîtront ici.',
              )
            else
              AgriPanel(
                children: [
                  for (final task in pending)
                    _PendingTaskRow(
                      task: task,
                      onOpen: () => widget.onOpen(task),
                      onRealize: _action(widget.onRealize, task),
                      onModify: _action(widget.onModify, task),
                      onCancel: _action(widget.onCancel, task),
                    ),
                ],
              ),
            const SizedBox(height: 14),
          ],
          if (done.isNotEmpty) ...[
            AgriPanelTitle(
              'Terminées',
              detail: countLabel(done.length, 'tâche'),
            ),
            AgriPanel(
              dividerIndent: _TaskRow.textIndent,
              children: [
                for (final task in done)
                  _TaskRow(task: task, onTap: () => widget.onOpen(task)),
              ],
            ),
          ],
        ],
      ],
    );
  }

  VoidCallback? _action(ValueChanged<PlannedTask>? action, PlannedTask task) =>
      action == null ? null : () => action(task);
}

/// Mois du planning : un trait par tâche, à la couleur de son avancement.
class PlannedTaskCalendar extends StatefulWidget {
  const PlannedTaskCalendar({
    super.key,
    required this.month,
    required this.tasks,
    required this.onMonthChanged,
    required this.onOpen,
    this.onAdd,
  });

  final DateTime month;
  final List<PlannedTask> tasks;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<PlannedTask> onOpen;
  final ValueChanged<DateTime>? onAdd;

  @override
  State<PlannedTaskCalendar> createState() => _PlannedTaskCalendarState();
}

class _PlannedTaskCalendarState extends State<PlannedTaskCalendar> {
  int? _pickedDay;

  @override
  void didUpdateWidget(PlannedTaskCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameMonth(oldWidget.month, widget.month)) {
      _pickedDay = null;
    }
  }

  void _shiftMonth(int months) => widget.onMonthChanged(
    DateTime(widget.month.year, widget.month.month + months),
  );

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final byDay = <int, List<PlannedTask>>{};
    for (final task in widget.tasks) {
      if (!DateUtils.isSameMonth(task.day, month)) continue;
      byDay.putIfAbsent(task.day.day, () => []).add(task);
    }
    final states = {
      for (final tasks in byDay.values)
        for (final task in tasks) task.status,
    };
    final today = DateTime.now();
    final busyDays = byDay.keys.toList()..sort();
    // Le mois en cours s'ouvre sur aujourd'hui, les autres sur leur première tâche.
    final day =
        _pickedDay ??
        (DateUtils.isSameMonth(today, month)
            ? today.day
            : busyDays.firstOrNull ?? 1);
    final date = DateTime(month.year, month.month, day);
    final dayTasks = byDay[day] ?? const <PlannedTask>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanel(
          children: [
            MonthHeader(
              month: month,
              onPrevious: () => _shiftMonth(-1),
              onNext: () => _shiftMonth(1),
            ),
            MonthGrid(
              month: month,
              marks: {
                for (final MapEntry(key: day, value: tasks) in byDay.entries)
                  day: [for (final task in tasks) task.status.color],
              },
              itemName: 'tâche',
              selectedDay: day,
              today: today,
              onSelect: (day) => setState(() => _pickedDay = day),
            ),
            if (states.isNotEmpty)
              MonthLegend(
                entries: {
                  for (final state in TaskStatus.values)
                    if (states.contains(state)) state.label: state.color,
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        AgriPanelTitle(
          dayLabel(date),
          detail: dayTasks.isEmpty
              ? null
              : countLabel(dayTasks.length, 'tâche'),
        ),
        if (dayTasks.isEmpty)
          const _MessagePanel(
            'Aucune tâche ce jour. Les jours occupés portent un trait de couleur.',
          )
        else
          AgriPanel(
            dividerIndent: _TaskRow.textIndent,
            children: [
              for (final task in dayTasks)
                _TaskRow(task: task, onTap: () => widget.onOpen(task)),
            ],
          ),
        if (widget.onAdd != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => widget.onAdd!(date),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Planifier une tâche ce jour'),
          ),
        ],
      ],
    );
  }
}

/// Étape de croissance de la culture, prête à afficher.
@immutable
class CropStageItem {
  const CropStageItem({
    required this.name,
    required this.start,
    required this.end,
  });

  final String name;
  final DateTime start;
  final DateTime end;
}

/// Étapes de la culture, de la mise en place à la récolte.
class CropStageList extends StatelessWidget {
  const CropStageList({
    super.key,
    required this.stages,
    required this.onOpen,
    this.today,
  });

  final List<CropStageItem> stages;
  final ValueChanged<int> onOpen;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final day = DateUtils.dateOnly(today ?? DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanelTitle(
          'Stades de la culture',
          detail: countLabel(stages.length, 'stade'),
        ),
        AgriPanel(
          dividerIndent: _StageRow.textIndent,
          children: [
            for (final (index, stage) in stages.indexed)
              _StageRow(
                stage: stage,
                isPast: DateUtils.dateOnly(stage.end).isBefore(day),
                isCurrent:
                    !day.isBefore(DateUtils.dateOnly(stage.start)) &&
                    !day.isAfter(DateUtils.dateOnly(stage.end)),
                onTap: () => onOpen(index),
              ),
          ],
        ),
      ],
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.stage,
    required this.isPast,
    required this.isCurrent,
    required this.onTap,
  });

  static const textIndent = 46.0;

  final CropStageItem stage;
  final bool isPast;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCurrent
                    ? AppColors.saffron
                    : isPast
                    ? AppColors.primary
                    : AppColors.white,
                border: isPast || isCurrent
                    ? null
                    : Border.all(color: AppColors.fieldBorder, width: 2),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stage.name, style: AppTextStyles.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    _capitalized(periodLabel(stage.start, stage.end)),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            if (isCurrent) ...[
              const SizedBox(width: 8),
              const AgriStatusBadge(
                label: 'En cours',
                tone: AgriBadgeTone.warning,
                compact: true,
              ),
            ],
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Tâche sur une ligne ; un appui ouvre sa fiche.
class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.onTap});

  static const textIndent = 66.0;

  final PlannedTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
        child: Row(
          children: [
            _TaskIcon(task),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.title, style: AppTextStyles.titleSmall),
                  const SizedBox(height: 2),
                  Text(task.when, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

class _PendingTaskRow extends StatelessWidget {
  const _PendingTaskRow({
    required this.task,
    required this.onOpen,
    required this.onRealize,
    required this.onModify,
    required this.onCancel,
  });

  final PlannedTask task;
  final VoidCallback onOpen;
  final VoidCallback? onRealize;
  final VoidCallback? onModify;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return AgriTaskRow(
      leading: _TaskIcon(task),
      title: task.title,
      when: task.when,
      status: task.status,
      note: task.isOutsideWindow ? 'Hors de la période conseillée' : null,
      onOpen: onOpen,
      onComplete: onRealize,
      onModify: onModify,
      onCancel: onCancel,
    );
  }
}

class _TaskIcon extends StatelessWidget {
  const _TaskIcon(this.task);

  final PlannedTask task;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        task.isDone ? Icons.check : task.icon,
        color: AppColors.primaryDark,
        size: 20,
      ),
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message, style: AppTextStyles.bodyMedium),
        ),
      ],
    );
  }
}

String _capitalized(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// Minuscules et sans accents, pour trouver « Récolte » en tapant « recolte ».
String _searchable(String text) {
  const accents = 'àâäçéèêëîïôöùûü';
  const plain = 'aaaceeeeiioouuu';
  return text.toLowerCase().trim().split('').map((letter) {
    final index = accents.indexOf(letter);
    return index < 0 ? letter : plain[index];
  }).join();
}
