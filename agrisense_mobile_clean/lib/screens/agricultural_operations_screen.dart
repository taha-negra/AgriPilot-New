import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import 'agricultural_operation_entry_screen.dart';

/// Saisie des travaux par catégorie, et accès à ceux déjà enregistrés.
class AgriculturalOperationsScreen extends StatelessWidget {
  const AgriculturalOperationsScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  /// `key` est le nom attendu par le serveur : il n'est pas accentué.
  static const _categories = [
    (
      title: 'Préparation du sol',
      key: 'Preparation du sol',
      detail: 'Labour, planches, faux semis',
      icon: Icons.terrain_outlined,
    ),
    (
      title: 'Semis et plantation',
      key: 'Semis & plantation',
      detail: 'Mise en place de la culture',
      icon: Icons.spa_outlined,
    ),
    (
      title: 'Irrigation',
      key: 'Irrigation',
      detail: 'Apports d’eau',
      icon: Icons.water_drop_outlined,
    ),
    (
      title: 'Fertilisation',
      key: 'Fertilisation',
      detail: 'Fumure de fond et couverture',
      icon: Icons.compost_outlined,
    ),
    (
      title: 'Traitement phytosanitaire',
      key: 'Traitement phytosanitaire',
      detail: 'Maladies, ravageurs, adventices',
      icon: Icons.health_and_safety_outlined,
    ),
    (
      title: 'Entretien cultural',
      key: 'Entretien cultural',
      detail: 'Binage, désherbage, buttage',
      icon: Icons.eco_outlined,
    ),
    (
      title: 'Surveillance',
      key: 'Surveillance / suivi cultural',
      detail: 'Observation au champ',
      icon: Icons.visibility_outlined,
    ),
    (
      title: 'Récolte',
      key: 'Recolte',
      detail: 'Quantités entrées en stock',
      icon: Icons.agriculture_outlined,
    ),
    (
      title: 'Autre',
      key: 'Autre',
      detail: 'Opération personnalisée',
      icon: Icons.add_circle_outline,
    ),
  ];

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _openHistory(
    BuildContext context,
    AgriculturalOperationsHistoryMode mode,
  ) {
    _push(
      context,
      AgriculturalOperationsHistoryScreen(
        user: user,
        exploitation: exploitation,
        mode: mode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = [
      AgriMenuRow(
        icon: Icons.history_outlined,
        title: 'Historique',
        subtitle: 'Consulter, modifier ou supprimer',
        onTap: () =>
            _openHistory(context, AgriculturalOperationsHistoryMode.list),
      ),
      AgriMenuRow(
        icon: Icons.calendar_month_outlined,
        title: 'Calendrier',
        subtitle: 'Ce qui a été fait, jour par jour',
        onTap: () =>
            _openHistory(context, AgriculturalOperationsHistoryMode.calendar),
      ),
    ];
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            const AgriAppBar(title: 'Opérations'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const AgriPanelTitle('Travaux enregistrés'),
                  _Entries(minWidth: 380, rows: records),
                  const SizedBox(height: 24),
                  const AgriPanelTitle('Enregistrer un travail'),
                  _Entries(
                    minWidth: 270,
                    maxColumns: 3,
                    gap: 12,
                    rows: [
                      for (final category in _categories)
                        AgriMenuRow(
                          icon: category.icon,
                          title: category.title,
                          subtitle: category.detail,
                          onTap: () => _push(
                            context,
                            AgriculturalOperationEntryScreen(
                              exploitation: exploitation,
                              categoryTitle: category.title,
                              categoryKey: category.key,
                            ),
                          ),
                        ),
                    ],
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

/// Entrées de la page : côte à côte sur ordinateur, dans un seul cadre sur
/// téléphone.
class _Entries extends StatelessWidget {
  const _Entries({
    required this.rows,
    required this.minWidth,
    this.maxColumns = 2,
    this.gap = 16,
  });

  final List<Widget> rows;
  final double minWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (AppSpacing.isPhone(context)) {
      return AgriPanel(dividerIndent: AgriMenuRow.textIndent, children: rows);
    }
    return AgriColumns(
      minWidth: minWidth,
      maxColumns: maxColumns,
      gap: gap,
      children: [
        for (final row in rows) AgriPanel(children: [row]),
      ],
    );
  }
}
