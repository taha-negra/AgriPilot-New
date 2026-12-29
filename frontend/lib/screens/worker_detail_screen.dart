import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/main_oeuvre_api.dart';
import '../theme/app_colors.dart';
import '../widgets/detail/detail_info_row.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../theme/app_spacing.dart';
import '../models/country.dart';
import '../widgets/workforce/worker_avatar.dart';

/// Vue detail d'un ouvrier (main d'oeuvre).
/// Affiche identite, contact, type de contrat, cout horaire, CNSS, remarque.
class WorkerDetailScreen extends StatefulWidget {
  const WorkerDetailScreen({
    super.key,
    required this.user,
    required this.worker,
    required this.onEdit,
  });

  final AppUser user;
  final WorkforcePerson worker;

  /// Ouvre le formulaire, puis rend la fiche à jour.
  final Future<WorkforcePerson?> Function(WorkforcePerson) onEdit;

  @override
  State<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends State<WorkerDetailScreen> {
  late WorkforcePerson worker = widget.worker;

  Future<void> _edit() async {
    final updated = await widget.onEdit(worker);
    if (updated == null || !mounted) return;
    setState(() => worker = updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody.form(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Ouvrier',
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
                      leading: WorkerAvatar(
                        photoUrl: worker.photoUrl,
                        name: worker.fullName,
                        size: 72,
                      ),
                      title: worker.fullName.isEmpty
                          ? 'Intervenant'
                          : worker.fullName,
                      subtitle: withAccents(worker.role ?? worker.typeLabel),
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

    if (worker.phone != null && worker.phone!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.phone_outlined,
          label: 'Téléphone',
          value: worker.phone!,
        ),
      );
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.badge_outlined,
        label: 'Catégorie',
        value: worker.categoryLabel,
      ),
    );

    if (worker.role != null && worker.role!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.work_outline,
          label: 'Rôle',
          value: withAccents(worker.role!),
        ),
      );
    }

    // Souvent la même que le rôle : l'écrire deux fois n'apprend rien.
    if (worker.usualTask != null &&
        worker.usualTask!.isNotEmpty &&
        worker.usualTask != worker.role) {
      rows.add(
        DetailInfoRow(
          icon: Icons.handyman_outlined,
          label: 'Intervention',
          value: withAccents(worker.usualTask!),
        ),
      );
    }

    if (worker.startDate != null && worker.startDate!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Date d’entrée',
          value: _formatDate(worker.startDate!),
        ),
      );
    }

    if (worker.retainedHourlyCost != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.payments_outlined,
          label: 'Coût horaire',
          value:
              '${formatNumber(worker.retainedHourlyCost!, decimals: 2)} $moneySymbol/h',
        ),
      );
    } else if (worker.hourlyCost != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.payments_outlined,
          label: 'Coût horaire',
          value:
              '${formatNumber(worker.hourlyCost!, decimals: 2)} $moneySymbol/h',
        ),
      );
    }

    if (worker.type == 'permanent' && worker.monthlySalary != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Salaire mensuel',
          value: formatMoney(worker.monthlySalary, decimals: 0),
        ),
      );
    }

    if (worker.declaredCnss == true && worker.cnssNumber != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.verified_user_outlined,
          label: Country.current.socialBody,
          value: worker.cnssNumber!,
        ),
      );
    }

    rows.add(
      DetailInfoRow(
        icon: Icons.toggle_on_outlined,
        label: 'Statut',
        value: '',
        trailing: DetailStateBadge(
          label: worker.active ? 'Actif' : 'Inactif',
          color: worker.active ? AppColors.success : AppColors.muted,
        ),
      ),
    );

    if (worker.remark != null && worker.remark!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.notes_rounded,
          label: 'Remarque',
          value: worker.remark!,
        ),
      );
    }

    return rows;
  }

  String _formatDate(String iso) {
    // Accepte YYYY-MM-DD ou full ISO ; affiche JJ/MM/AAAA.
    final source = iso.length >= 10 ? iso.substring(0, 10) : iso;
    final parts = source.split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return source;
  }
}
