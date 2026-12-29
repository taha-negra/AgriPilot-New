import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../agri_data_table.dart';
import '../agri_panel.dart';
import '../agri_tabs.dart';
import '../agri_task_row.dart';
import '../parcel_plan/parcel_thumbnail.dart';
import '../search_field.dart';
import '../task_status.dart';
import 'planned_tasks.dart';
import '../../utils/search_normalizer.dart';
import '../agri_fade.dart';

/// Tâche du planning et la parcelle où elle se fait.
@immutable
class FarmTask {
  const FarmTask({
    required this.task,
    required this.parcelId,
    required this.parcel,
    this.operationId,
    this.realOperationId,
  });

  final PlannedTask task;
  final int parcelId;
  final String parcel;

  /// Identifiant dans le planning enregistré.
  final int? operationId;

  /// Identifiant du travail enregistré, quand la tâche est terminée.
  final int? realOperationId;
}

/// Vues de la planification, dans l'ordre des onglets.
enum PlanningTab { todo, late, done, calendar, parcels }

/// Les tâches de toute la ferme, réparties en onglets.
class FarmPlanningBoard extends StatefulWidget {
  const FarmPlanningBoard({
    super.key,
    required this.tasks,
    required this.tab,
    required this.onTab,
    required this.onOpen,
    required this.onRealize,
    required this.onModify,
    required this.onCancel,
    required this.onAdd,
    required this.parcelView,
  });

  final List<FarmTask> tasks;
  final PlanningTab tab;
  final ValueChanged<PlanningTab> onTab;
  final ValueChanged<FarmTask> onOpen;
  final ValueChanged<FarmTask> onRealize;
  final ValueChanged<FarmTask> onModify;
  final ValueChanged<FarmTask> onCancel;
  final ValueChanged<DateTime> onAdd;

  /// Contenu du dernier onglet : le calendrier d'une seule parcelle.
  final Widget parcelView;

  @override
  State<FarmPlanningBoard> createState() => _FarmPlanningBoardState();
}

class _FarmPlanningBoardState extends State<FarmPlanningBoard> {
  static const _firstOnes = 10;
  static const _searchFrom = 8;

  final _search = TextEditingController();
  DateTime _month = DateUtils.dateOnly(DateTime.now());
  bool _showAll = false;

  @override
  void didUpdateWidget(FarmPlanningBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab != widget.tab) _showAll = false;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<FarmTask> _tasksOf(PlanningTab tab) {
    bool belongs(FarmTask item) => switch (tab) {
      PlanningTab.todo => !item.task.isDone,
      PlanningTab.late => item.task.status == TaskStatus.late,
      PlanningTab.done => item.task.isDone,
      PlanningTab.calendar || PlanningTab.parcels => false,
    };
    final tasks = widget.tasks.where(belongs).toList()
      ..sort((a, b) => a.task.day.compareTo(b.task.day));
    // Les travaux terminés se lisent du plus récent au plus ancien.
    return tab == PlanningTab.done ? tasks.reversed.toList() : tasks;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriTabs(
          selected: widget.tab.index,
          onSelect: (index) => widget.onTab(PlanningTab.values[index]),
          tabs: [
            AgriTab('À faire', count: _tasksOf(PlanningTab.todo).length),
            AgriTab('En retard', count: _tasksOf(PlanningTab.late).length),
            AgriTab('Terminées', count: _tasksOf(PlanningTab.done).length),
            const AgriTab('Calendrier'),
            const AgriTab('Par parcelle'),
          ],
        ),
        const SizedBox(height: 16),
        AgriFade(
          step: widget.tab.index,
          slides: true,
          child: switch (widget.tab) {
            PlanningTab.calendar => _buildCalendar(),
            PlanningTab.parcels => widget.parcelView,
            _ => _buildList(),
          },
        ),
      ],
    );
  }

  Widget _buildList() {
    final tasks = _tasksOf(widget.tab);
    if (tasks.isEmpty) return _buildEmpty();

    final query = _search.text.trim();
    final found = [
      for (final item in tasks)
        if (query.isEmpty ||
            normalizedSearchContains(
              '${item.task.title} ${item.parcel}',
              query,
            ))
          item,
    ];
    final hidden = _showAll ? 0 : found.length - _firstOnes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tasks.length >= _searchFrom) ...[
          SearchField(
            controller: _search,
            hintText: AppSpacing.isPhone(context)
                ? 'Opération ou parcelle'
                : 'Rechercher une opération ou une parcelle',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
        ],
        if (found.isEmpty)
          _Note('Aucune opération ne correspond à « $query ».')
        else
          _buildTable(hidden > 0 ? found.sublist(0, _firstOnes) : found),
        if (hidden > 0) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => setState(() => _showAll = true),
              child: Text(
                hidden == 1
                    ? 'Afficher la dernière'
                    : 'Afficher les $hidden autres',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTable(List<FarmTask> tasks) {
    final isDone = widget.tab == PlanningTab.done;
    return AgriDataTable<FarmTask>(
      rows: tasks,
      onOpen: widget.onOpen,
      columns: [
        AgriTableColumn(
          label: 'Opération',
          flex: 5,
          cell: (item) => AgriNameCell(item.task.title),
        ),
        AgriTableColumn(
          label: 'Parcelle',
          flex: 4,
          cell: (item) => Row(
            children: [
              ParcelThumbnail(
                parcelId: item.parcelId,
                parcelName: item.parcel,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(child: AgriTextCell(item.parcel)),
            ],
          ),
        ),
        AgriTableColumn(
          label: isDone ? 'Terminée le' : 'Échéance',
          flex: 3,
          cell: (item) => AgriTextCell(taskDate(item.task.day)),
        ),
        if (!isDone)
          AgriTableColumn(
            label: 'Statut',
            flex: 2,
            cell: (item) => TaskStatusBadge(item.task.status),
          ),
      ],
      trailingWidth: isDone ? 48 : 212,
      trailing: (item) => isDone
          ? const AgriRowChevron()
          : AgriTaskActions(
              labelled: true,
              onComplete: () => widget.onRealize(item),
              onModify: () => widget.onModify(item),
              onCancel: () => widget.onCancel(item),
            ),
      compact: (item) => AgriTaskRow(
        leading: ParcelThumbnail(
          parcelId: item.parcelId,
          parcelName: item.parcel,
        ),
        title: item.task.title,
        place: item.parcel,
        when: taskDate(item.task.day),
        status: isDone ? null : item.task.status,
        onOpen: () => widget.onOpen(item),
        onComplete: isDone ? null : () => widget.onRealize(item),
        onModify: isDone ? null : () => widget.onModify(item),
        onCancel: isDone ? null : () => widget.onCancel(item),
      ),
    );
  }

  Widget _buildCalendar() {
    return PlannedTaskCalendar(
      month: _month,
      tasks: [for (final item in widget.tasks) item.task],
      onMonthChanged: (month) => setState(() => _month = month),
      onOpen: (task) =>
          widget.onOpen(widget.tasks.firstWhere((item) => item.task == task)),
      onAdd: widget.onAdd,
    );
  }

  Widget _buildEmpty() {
    return switch (widget.tab) {
      PlanningTab.late => const _Note(
        'Aucun retard : toutes les opérations prévues sont faites ou à venir.',
      ),
      PlanningTab.done => const _Note(
        'Les opérations que vous marquez terminées apparaîtront ici.',
      ),
      _ => _Note(
        'Rien à faire pour le moment. Créez le calendrier d’une parcelle pour voir ses prochaines opérations.',
        actionLabel: 'Choisir une parcelle',
        onAction: () => widget.onTab(PlanningTab.parcels),
      ),
    };
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: AppTextStyles.bodyMedium),
              if (onAction != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
