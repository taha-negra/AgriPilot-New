import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/main_oeuvre_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/empty_state.dart';
import '../widgets/search_field.dart';
import 'worker_detail_screen.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../theme/app_spacing.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/live_server_data.dart';
import '../models/country.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/workforce/worker_avatar.dart';
import '../widgets/workforce/worker_form.dart';
import '../widgets/agri_fade.dart';

class MainOeuvreScreen extends StatefulWidget {
  const MainOeuvreScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<MainOeuvreScreen> createState() => _MainOeuvreScreenState();
}

class _MainOeuvreScreenState extends State<MainOeuvreScreen>
    with LiveServerData {
  final _api = MainOeuvreApi();
  late AppUser _currentUser;

  var _isLoading = true;
  String? _error;
  var _workers = <WorkforcePerson>[];
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  List<String> get serverData => const ['/main-oeuvre'];

  @override
  Future<void> reloadQuietly() => _load();

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = _workers.isEmpty;
      _error = null;
    });
    try {
      final rows = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _workers = rows;
        _isLoading = false;
      });
    } on MainOeuvreApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la main-d’œuvre impossible';
        _isLoading = false;
      });
    }
  }

  Future<void> _openForm({WorkforcePerson? worker}) async {
    final saved = await showAgriSheet<bool>(
      context,
      isForm: worker != null,
      builder: (_) =>
          WorkerForm(exploitationId: widget.exploitation.id, worker: worker),
    );
    if (saved != true) return;
    await _load();
    if (!mounted) return;
    _showMessage(
      worker == null ? 'Ouvrier ajouté.' : 'Fiche modifiée.',
      type: AgriSnackType.success,
    );
  }

  Future<void> _toggleActive(WorkforcePerson worker) async {
    try {
      await _api.setActive(worker.cin, !worker.active);
      await _load();
      if (!mounted) return;
      _showMessage(
        worker.active
            ? '${worker.fullName} est désactivé.'
            : '${worker.fullName} est de nouveau actif.',
        type: AgriSnackType.success,
      );
    } on MainOeuvreApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Changement de statut impossible');
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  List<WorkforcePerson> get _permanentWorkers => [
    for (final worker in _workers)
      if (worker.type == 'permanent') worker,
  ];

  void _openDetail(WorkforcePerson worker) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkerDetailScreen(
          user: _currentUser,
          worker: worker,
          onEdit: (current) async {
            await _openForm(worker: current);
            return _workers.where((row) => row.cin == current.cin).firstOrNull;
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Main-d’œuvre',
              primaryAction: AgriPageAction(
                label: 'Ajouter un ouvrier',
                onPressed: () => _openForm(),
              ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _load,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(step: _isLoading, children: _buildContent()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent() {
    if (_isLoading) return const [AgriListSkeleton(rows: 6)];
    if (_error != null) {
      return [AgriErrorState(message: _error!, onRetry: _load)];
    }
    final workers = _permanentWorkers;
    if (workers.isEmpty) {
      return [
        EmptyState(
          icon: Icons.groups_2_outlined,
          title: 'Aucun ouvrier pour le moment',
          subtitle:
              'Ajoutez vos ouvriers permanents pour suivre leurs coûts et les affecter aux opérations.',
          actionLabel: 'Ajouter un ouvrier',
          onAction: () => _openForm(),
        ),
      ];
    }
    final found = [
      for (final worker in workers)
        if (normalizedSearchContains(
          '${worker.fullName} ${worker.role ?? ''}',
          _searchQuery,
        ))
          worker,
    ];
    return [
      SearchField(
        controller: _searchController,
        hintText: 'Rechercher un ouvrier',
        onChanged: (value) => setState(() => _searchQuery = value.trim()),
      ),
      const SizedBox(height: 16),
      if (found.isEmpty)
        const EmptyState(
          icon: Icons.search_off,
          title: 'Aucun ouvrier ne correspond',
          subtitle: 'Essayez un autre nom ou une autre fonction.',
        )
      else
        _buildTable(found),
    ];
  }

  Widget _buildTable(List<WorkforcePerson> workers) {
    Widget menu(WorkforcePerson worker) => AgriRowMenu([
      AgriRowAction('Modifier', () => _openForm(worker: worker)),
      AgriRowAction(
        worker.active ? 'Désactiver' : 'Réactiver',
        () => _toggleActive(worker),
        danger: worker.active,
      ),
    ]);
    Widget avatar(WorkforcePerson worker) =>
        WorkerAvatar(photoUrl: worker.photoUrl, name: worker.fullName);
    String role(WorkforcePerson worker) =>
        withAccents(worker.role ?? worker.categoryLabel);
    return AgriDataTable<WorkforcePerson>(
      rows: workers,
      onOpen: _openDetail,
      columns: [
        AgriTableColumn(
          label: 'Ouvrier',
          flex: 4,
          cell: (worker) => AgriNameCell(
            worker.fullName,
            leading: avatar(worker),
            detail: role(worker),
          ),
        ),
        AgriTableColumn(
          label: 'Catégorie',
          flex: 3,
          cell: (worker) => AgriTextCell(worker.categoryLabel),
        ),
        AgriTableColumn(
          label: Country.current.socialBody,
          cell: (worker) => AgriTextCell(
            worker.declaredCnss == true ? 'Déclaré' : 'Non déclaré',
          ),
        ),
        AgriTableColumn(
          label: 'Charges par mois',
          numeric: true,
          cell: (worker) => AgriTextCell(
            formatMoney(worker.monthlySocialContributions, decimals: 0),
          ),
        ),
        AgriTableColumn(
          label: 'Coût horaire',
          numeric: true,
          cell: (worker) =>
              AgriTextCell(formatCostPerHour(worker.hourlyCost), strong: true),
        ),
        AgriTableColumn(
          label: 'Statut',
          cell: (worker) => _StatusPill(active: worker.active),
        ),
      ],
      trailing: menu,
      compact: (worker) => AgriListRow(
        leading: avatar(worker),
        title: worker.fullName,
        subtitle: role(worker),
        badge: worker.active ? null : const _StatusPill(active: false),
        value: formatCostPerHour(worker.hourlyCost),
        valueBelow: true,
        menu: menu(worker),
        onTap: () => _openDetail(worker),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => AgriStatusBadge(
    label: active ? 'Actif' : 'Désactivé',
    tone: active ? AgriBadgeTone.success : AgriBadgeTone.neutral,
    compact: true,
  );
}
