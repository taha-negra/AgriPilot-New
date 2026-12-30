import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/equipement_api.dart';
import '../theme/app_colors.dart';
import '../utils/material_visual.dart';
import '../widgets/detail/detail_info_row.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../theme/app_spacing.dart';

/// Vue detail d'un equipement permanent.
/// Affiche les informations cles + le cout horaire calcule par le backend
/// (amortissement + entretien) selon les references scientifiques ASABE / INRA.
class EquipmentDetailScreen extends StatefulWidget {
  const EquipmentDetailScreen({
    super.key,
    required this.user,
    required this.equipment,
    required this.onEdit,
  });

  final AppUser user;
  final EquipmentItem equipment;

  /// Ouvre le formulaire, puis rend la fiche à jour.
  final Future<EquipmentItem?> Function(EquipmentItem) onEdit;

  @override
  State<EquipmentDetailScreen> createState() => _EquipmentDetailScreenState();
}

class _EquipmentDetailScreenState extends State<EquipmentDetailScreen> {
  late EquipmentItem equipment = widget.equipment;

  Future<void> _edit() async {
    final updated = await widget.onEdit(equipment);
    if (updated == null || !mounted) return;
    setState(() => equipment = updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody.form(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Équipement',
              primaryAction: AgriPageAction(
                label: 'Modifier',
                icon: Icons.edit_outlined,
                onPressed: _edit,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: AppSpacing.page,
                child: Column(
                  children: [
                    DetailHeader(
                      leading: _Avatar(
                        visual: resolveMaterialVisual(
                          referenceName: equipment.referenceName,
                          family: equipment.family,
                        ),
                      ),
                      title: equipment.internalName,
                      subtitle: equipment.referenceName,
                    ),
                    const SizedBox(height: 20),
                    AgriPanel(dividerIndent: 50, children: _buildRows()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRows() {
    final rows = <Widget>[];

    rows.add(
      DetailInfoRow(
        icon: Icons.calendar_today_outlined,
        label: 'Année d’achat',
        value: equipment.acquisitionYear != null
            ? equipment.acquisitionYear.toString()
            : 'Non renseignée',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.category_outlined,
        label: 'Catégorie',
        value: equipment.family,
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.precision_manufacturing_outlined,
        label: 'Type',
        value: equipment.referenceName,
      ),
    );

    if (equipment.purchasePrice > 0) {
      rows.add(
        DetailInfoRow(
          icon: Icons.sell_outlined,
          label: 'Prix d’achat',
          value: formatMoney(equipment.purchasePrice, decimals: 0),
        ),
      );
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.timelapse_outlined,
        label: 'Heures par an',
        value: '${formatQuantity(equipment.annualHours)} h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.schedule_outlined,
        label: 'Durée de vie retenue',
        value: '${formatQuantity(equipment.lifeYears)} ans',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.payments_outlined,
        label: 'Coût d’utilisation',
        value:
            '${formatNumber(equipment.hourlyCostWithoutFuel, decimals: 2)} $moneySymbol/h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.trending_down_outlined,
        label: 'Amortissement',
        value:
            '${formatNumber(equipment.hourlyDepreciation, decimals: 2)} $moneySymbol/h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.build_outlined,
        label: 'Entretien',
        value:
            '${formatNumber(equipment.hourlyMaintenance, decimals: 2)} $moneySymbol/h',
      ),
    );

    if (equipment.motorized) {
      rows.add(
        DetailInfoRow(
          icon: Icons.local_gas_station_outlined,
          label: 'Carburant',
          value: equipment.fuelLabel ?? 'Non renseigné',
        ),
      );
      if (equipment.consumptionLH != null && equipment.consumptionLH! > 0) {
        rows.add(
          DetailInfoRow(
            icon: Icons.water_drop_outlined,
            label: 'Consommation',
            value: '${formatQuantity(equipment.consumptionLH!)} L/h',
          ),
        );
      }
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.health_and_safety_outlined,
        label: 'État',
        value: '',
        trailing: DetailStateBadge(
          label: _stateLabel(equipment.currentState),
          color: _stateColor(equipment.currentState),
        ),
      ),
    );

    return rows;
  }

  String _stateLabel(String state) {
    switch (state.toLowerCase()) {
      case 'bon':
        return 'Bon';
      case 'moyen':
        return 'Moyen';
      case 'mauvais':
        return 'Mauvais';
      case 'a_reparer':
      case 'a reparer':
      case 'à réparer':
        return 'À réparer';
      default:
        return state.isEmpty ? 'Bon' : state;
    }
  }

  Color _stateColor(String state) {
    switch (state.toLowerCase()) {
      case 'bon':
        return AppColors.success; // vert ENA-AgriPilot
      case 'moyen':
        return AppColors.warning;
      case 'mauvais':
      case 'a_reparer':
      case 'à réparer':
        return AppColors.error;
      default:
        return AppColors.success;
    }
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.visual});

  final MaterialVisual visual;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(visual.icon, size: 36, color: AppColors.primaryDark),
    );
  }
}
