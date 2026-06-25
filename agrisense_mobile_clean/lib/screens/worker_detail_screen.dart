import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/main_oeuvre_api.dart';
import '../theme/app_colors.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/profile_icon_button.dart';

/// Vue detail d'un ouvrier (main d'oeuvre).
/// Affiche identite, contact, type de contrat, cout horaire, CNSS, remarque.
class WorkerDetailScreen extends StatelessWidget {
  const WorkerDetailScreen({
    super.key,
    required this.user,
    required this.worker,
  });

  final AppUser user;
  final WorkforcePerson worker;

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
                      initial: _avatarInitial(),
                      photoUrl: worker.photoUrl,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      worker.fullName.isEmpty ? 'Intervenant' : worker.fullName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      worker.role ?? worker.typeLabel,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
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

  String _avatarInitial() {
    final source = worker.firstName?.isNotEmpty == true
        ? worker.firstName!
        : worker.name;
    return source.isEmpty ? '?' : source.substring(0, 1).toUpperCase();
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
        label: 'Categorie',
        value: worker.categoryLabel,
      ),
    );

    if (worker.role != null && worker.role!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.work_outline,
          label: 'Role',
          value: worker.role!,
        ),
      );
    }

    if (worker.usualTask != null && worker.usualTask!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.handyman_outlined,
          label: 'Intervention',
          value: worker.usualTask!,
        ),
      );
    }

    if (worker.startDate != null && worker.startDate!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.calendar_today_outlined,
          label: "Date d'entrée",
          value: _formatDate(worker.startDate!),
        ),
      );
    }

    if (worker.retainedHourlyCost != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.payments_outlined,
          label: 'Coût horaire',
          value: '${_fmt(worker.retainedHourlyCost!)} MAD/h',
        ),
      );
    } else if (worker.hourlyCost != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.payments_outlined,
          label: 'Coût horaire',
          value: '${_fmt(worker.hourlyCost!)} MAD/h',
        ),
      );
    }

    if (worker.type == 'permanent' && worker.monthlySalary != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Salaire mensuel',
          value: '${_fmt(worker.monthlySalary!)} MAD',
        ),
      );
    }

    if (worker.declaredCnss == true && worker.cnssNumber != null) {
      rows.add(
        DetailInfoRow(
          icon: Icons.verified_user_outlined,
          label: 'CNSS',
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
          color: worker.active
              ? const Color(0xFF12A36F)
              : const Color(0xFFB3B6B5),
        ),
      ),
    );

    if (worker.remark != null && worker.remark!.isNotEmpty) {
      rows.add(
        DetailInfoRow(
          icon: Icons.star_outline,
          label: 'Remarque',
          value: worker.remark!,
        ),
      );
    }

    return rows;
  }

  String _fmt(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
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
              "Main D'oeuvre",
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
  const _Avatar({required this.initial, this.photoUrl});

  final String initial;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return Container(
      width: 130,
      height: 130,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: CircleAvatar(
        radius: 65,
        backgroundColor: AppColors.primary,
        foregroundImage: hasPhoto ? _imageProvider(photoUrl!) : null,
        onForegroundImageError: hasPhoto ? (_, _) {} : null,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 56,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

ImageProvider _imageProvider(String url) {
  if (url.startsWith('data:')) {
    final commaIdx = url.indexOf(',');
    if (commaIdx > 0) {
      try {
        return MemoryImage(base64Decode(url.substring(commaIdx + 1)));
      } catch (_) {}
    }
  }
  return NetworkImage(url);
}
