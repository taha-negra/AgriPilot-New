import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/economic_analysis_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/profile_icon_button.dart';

class LaborEconomyScreen extends StatefulWidget {
  const LaborEconomyScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<LaborEconomyScreen> createState() => _LaborEconomyScreenState();
}

class _LaborEconomyScreenState extends State<LaborEconomyScreen> {
  final _api = EconomicAnalysisApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  WorkforceSalaryDistribution? _distribution;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadDistribution();
  }

  Future<void> _loadDistribution() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _api.workforceSalaryDistribution(
        widget.exploitation.id,
      );
      if (!mounted) return;
      setState(() {
        _distribution = data;
        _isLoading = false;
      });
    } on EconomicAnalysisApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la répartition des salaires impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final distribution = _distribution;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Main-d’œuvre',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadDistribution,
                color: AppColors.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _IntroCard(exploitationName: widget.exploitation.name),
                    const SizedBox(height: 12),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _MessageCard(
                        icon: Icons.warning_amber_rounded,
                        title: 'Analyse indisponible',
                        message: _error!,
                      )
                    else if (distribution == null || distribution.isEmpty)
                      const _MessageCard(
                        icon: Icons.groups_outlined,
                        title: 'Aucun permanent actif',
                        message:
                            'Ajoutez des salariés permanents actifs pour visualiser la répartition des salaires par catégorie.',
                      )
                    else ...[
                      _SummaryCard(distribution: distribution),
                      const SizedBox(height: 12),
                      _SalaryStackedBarCard(distribution: distribution),
                      const SizedBox(height: 12),
                      for (final category in distribution.categories) ...[
                        _CategorySalaryCard(category: category),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.exploitationName});

  final String exploitationName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.groups_2_outlined,
              color: AppColors.primaryDark,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exploitationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Répartition mensuelle des salaires permanents par catégorie métier.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SalaryStackedBarCard extends StatelessWidget {
  const _SalaryStackedBarCard({required this.distribution});

  final WorkforceSalaryDistribution distribution;

  @override
  Widget build(BuildContext context) {
    final categories = distribution.categories
        .where((category) => category.monthlyTotalCost > 0)
        .toList(growable: false);
    if (categories.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Répartition des salaires',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'La barre montre la part de chaque catégorie dans la masse salariale mensuelle permanente.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 54,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < categories.length; i++)
                    Expanded(
                      flex: math.max(
                        1,
                        (categories[i].percentage * 10).round(),
                      ),
                      child: Tooltip(
                        message:
                            '${categories[i].label}\n'
                            '${formatCurrencyMad(categories[i].monthlyTotalCost)}'
                            ' - ${formatNumber(categories[i].percentage, decimals: 1)} %',
                        child: Container(
                          color: _salaryColor(i),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: categories[i].percentage >= 12
                              ? Text(
                                  '${formatNumber(categories[i].percentage, decimals: 0)}%',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < categories.length; i++)
                _SalaryLegendChip(
                  color: _salaryColor(i),
                  category: categories[i],
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Rappel : ces salaires permanents sont des coûts fixes analysés ici. Dans les coûts directs des opérations, AgriPilot ne compte que la main-d’œuvre occasionnelle.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _SalaryLegendChip extends StatelessWidget {
  const _SalaryLegendChip({required this.color, required this.category});

  final Color color;
  final WorkforceSalaryCategory category;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          '${category.label}\n'
          'Salariés : ${category.workersCount}\n'
          'Total : ${formatCurrencyMad(category.monthlyTotalCost)}',
      child: Container(
        constraints: const BoxConstraints(minWidth: 150),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF3FAF6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFDDE9E3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    category.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatCurrencyMad(category.monthlyTotalCost)} - '
                    '${formatNumber(category.percentage, decimals: 1)} %',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.distribution});

  final WorkforceSalaryDistribution distribution;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Masse salariale mensuelle',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _MetricTile(
                label: 'Total retenu',
                value: formatCurrencyMad(distribution.monthlyPayrollTotal),
              ),
              _MetricTile(
                label: 'Salaires',
                value: formatCurrencyMad(distribution.monthlySalaryTotal),
              ),
              _MetricTile(
                label: 'Cotisations',
                value: formatCurrencyMad(
                  distribution.monthlySocialContributionsTotal,
                ),
              ),
              _MetricTile(
                label: 'Permanents actifs',
                value: '${distribution.workersCount}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Base du calcul : salaire mensuel + cotisations sociales mensuelles des salariés permanents actifs.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySalaryCard extends StatelessWidget {
  const _CategorySalaryCard({required this.category});

  final WorkforceSalaryCategory category;

  @override
  Widget build(BuildContext context) {
    final progress = (category.percentage / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  category.label,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${formatNumber(category.percentage, decimals: 1)} %',
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: const Color(0xFFE1ECE6),
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SmallPill(label: 'Salariés', value: '${category.workersCount}'),
              _SmallPill(
                label: 'Coût mensuel',
                value: formatCurrencyMad(category.monthlyTotalCost),
              ),
              _SmallPill(
                label: 'Salaire',
                value: formatCurrencyMad(category.monthlySalary),
              ),
              _SmallPill(
                label: 'Cotisations',
                value: formatCurrencyMad(category.monthlySocialContributions),
              ),
              if (category.averageHourlyCost != null)
                _SmallPill(
                  label: 'Coût horaire moyen',
                  value: formatCostPerHour(category.averageHourlyCost),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF3FAF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
          children: [
            TextSpan(
              text: '$label : ',
              style: const TextStyle(color: AppColors.muted),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 40),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

Color _salaryColor(int index) {
  const colors = [
    Color(0xFF1F7A3A),
    Color(0xFF65B857),
    Color(0xFFF0A23A),
    Color(0xFF2F80ED),
    Color(0xFF9B5DE5),
    Color(0xFFE25555),
  ];
  return colors[index % colors.length];
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFDDE9E3)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}
