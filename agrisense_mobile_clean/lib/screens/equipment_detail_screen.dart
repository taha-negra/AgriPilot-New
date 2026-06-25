import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/equipement_api.dart';
import '../theme/app_colors.dart';
import '../utils/material_visual.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/profile_icon_button.dart';

/// Vue detail d'un equipement permanent.
/// Affiche les informations cles + le cout horaire calcule par le backend
/// (amortissement + entretien) selon les references scientifiques ASABE / INRA.
class EquipmentDetailScreen extends StatelessWidget {
  const EquipmentDetailScreen({
    super.key,
    required this.user,
    required this.equipment,
  });

  final AppUser user;
  final EquipmentItem equipment;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _Header(user: user, onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  children: [
                    _Avatar(
                      visual: resolveMaterialVisual(
                        referenceName: equipment.referenceName,
                        family: equipment.family,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      equipment.internalName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ID:${equipment.id.toString().padLeft(6, '0')}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE1ECE8)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(children: _buildRows()),
                    ),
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
        label: "Date d'acquisition",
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
          icon: Icons.attach_money,
          label: "Prix d'achat",
          value: '${_fmt(equipment.purchasePrice)} MAD',
        ),
      );
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.timelapse_outlined,
        label: 'Heures par an',
        value: '${_fmt(equipment.annualHours)} h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.schedule_outlined,
        label: 'Durée de vie retenue',
        value: '${_fmt(equipment.lifeYears)} ans',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.payments_outlined,
        label: "Coût d'utilisation",
        value: '${_fmt(equipment.hourlyCostWithoutFuel)} MAD/h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.trending_down_outlined,
        label: 'Amortissement',
        value: '${_fmt(equipment.hourlyDepreciation)} MAD/h',
      ),
    );

    rows.add(
      DetailInfoRow(
        icon: Icons.build_outlined,
        label: 'Entretien',
        value: '${_fmt(equipment.hourlyMaintenance)} MAD/h',
      ),
    );

    if (equipment.motorized) {
      rows.add(
        DetailInfoRow(
          icon: Icons.local_gas_station_outlined,
          label: 'Carburant',
          value: equipment.fuelType ?? 'Non renseigné',
        ),
      );
      if (equipment.consumptionLH != null && equipment.consumptionLH! > 0) {
        rows.add(
          DetailInfoRow(
            icon: Icons.water_drop_outlined,
            label: 'Consommation',
            value: '${_fmt(equipment.consumptionLH!)} L/h',
          ),
        );
      }
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.chat_bubble_outline,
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

  String _fmt(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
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
        return const Color(0xFF12A36F); // vert AgriPilot
      case 'moyen':
        return const Color(0xFFE9A23B);
      case 'mauvais':
      case 'a_reparer':
      case 'à réparer':
        return const Color(0xFFD64545);
      default:
        return const Color(0xFF12A36F);
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.onBack});

  final AppUser user;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Retour',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back, color: AppColors.text),
          ),
          const Expanded(
            child: Text(
              'Equipement & Matériels',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.text,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          SizedBox(width: 48, child: ProfileIconButton(user: user)),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.visual});

  final MaterialVisual visual;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 130,
      height: 130,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            visual.background,
            Color.lerp(visual.background, Colors.black, 0.18) ??
                visual.background,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: visual.background.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(visual.icon, size: 64, color: visual.foreground),
    );
  }
}
