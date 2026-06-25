import 'package:flutter/material.dart';

import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_pill_button.dart';

class FinalCampaignBilanScreen extends StatefulWidget {
  const FinalCampaignBilanScreen({super.key, required this.parcel});

  final FarmParcel parcel;

  @override
  State<FinalCampaignBilanScreen> createState() =>
      _FinalCampaignBilanScreenState();
}

class _FinalCampaignBilanScreenState extends State<FinalCampaignBilanScreen> {
  final EconomicMarginApi _api = EconomicMarginApi();
  late Future<EconomicFinalBilan> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final parcelId = widget.parcel.backendId;
    if (parcelId == null) return;
    _future = _api.finalCampaignBilan(
      parcelId: parcelId,
      parcelleCultureId: widget.parcel.parcelleCultureId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Bilan economique',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (!widget.parcel.isCampaignClosed) {
      return const _LockedBilanMessage(
        message:
            'Le bilan economique final sera disponible apres cloture de la campagne.',
      );
    }
    if (widget.parcel.backendId == null) {
      return const _LockedBilanMessage(
        message:
            'Cette parcelle doit etre synchronisee avant de calculer son bilan final.',
      );
    }

    return FutureBuilder<EconomicFinalBilan>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return _ErrorBilanState(
            message: _errorMessage(snapshot.error),
            onRetry: () {
              setState(_reload);
            },
          );
        }
        final bilan = snapshot.data;
        if (bilan == null) {
          return _ErrorBilanState(
            message: 'Bilan economique indisponible.',
            onRetry: () {
              setState(_reload);
            },
          );
        }
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            setState(_reload);
            await _future;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: [
              _BilanHeaderCard(bilan: bilan),
              const SizedBox(height: 12),
              _SummaryGrid(summary: bilan.summary),
              const SizedBox(height: 12),
              if (bilan.warnings.isNotEmpty) ...[
                _WarningsCard(warnings: bilan.warnings),
                const SizedBox(height: 12),
              ],
              _ProductionCard(production: bilan.production),
              const SizedBox(height: 12),
              _ChargesCard(charges: bilan.chargeSummary),
              const SizedBox(height: 12),
              _SalesCard(sales: bilan.sales),
              const SizedBox(height: 12),
              _CostsCard(costs: bilan.costs),
            ],
          ),
        );
      },
    );
  }

  static String _errorMessage(Object? error) {
    if (error is EconomicMarginApiException) return error.message;
    return 'Chargement du bilan economique impossible.';
  }
}

class _BilanHeaderCard extends StatelessWidget {
  const _BilanHeaderCard({required this.bilan});

  final EconomicFinalBilan bilan;

  @override
  Widget build(BuildContext context) {
    final summary = bilan.summary;
    final margin = summary.completeMargin ?? summary.marginAfterSalesCharges;
    final marginColor = margin >= 0 ? AppColors.success : AppColors.error;
    final subtitle = [
      if (bilan.culture != null) bilan.culture,
      if (bilan.variety != null) bilan.variety,
      formatHectares(bilan.surface),
    ].whereType<String>().join(' - ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.verified_outlined,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bilan.parcelName,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: marginColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: marginColor.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Marge finale retenue',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatCurrencyMad(margin, decimals: 0),
                  style: TextStyle(
                    color: marginColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Du ${formatDateFr(bilan.dateDebut)} au ${formatDateFr(bilan.dateFin ?? bilan.dateCloture)}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _InfoLine(
            icon: Icons.lock_outline,
            text:
                'Campagne cloturee le ${formatDateFr(bilan.dateCloture)}. Ce bilan est accessible uniquement en fin de campagne.',
          ),
        ],
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final EconomicFinalBilanSummary summary;

  @override
  Widget build(BuildContext context) {
    final items = [
      _MetricData(
        'Recettes',
        formatCurrencyMad(summary.revenue, decimals: 0),
        Icons.payments_outlined,
        AppColors.success,
      ),
      _MetricData(
        'Couts directs',
        formatCurrencyMad(summary.directCosts, decimals: 0),
        Icons.receipt_long_outlined,
        AppColors.earth,
      ),
      _MetricData(
        'Charges de vente',
        formatCurrencyMad(summary.salesCharges, decimals: 0),
        Icons.local_shipping_outlined,
        AppColors.sky,
      ),
      _MetricData(
        'Couts fixes',
        formatCurrencyMad(summary.fixedCosts, decimals: 0),
        Icons.groups_2_outlined,
        AppColors.wheat,
      ),
      _MetricData(
        'Cout total',
        formatCurrencyMad(summary.totalCost, decimals: 0),
        Icons.account_balance_wallet_outlined,
        AppColors.warning,
      ),
      _MetricData(
        'Marge / ha',
        '${formatCurrencyMad(summary.completeMarginPerHa, decimals: 0)}/ha',
        Icons.trending_up_outlined,
        (summary.completeMargin ?? 0) >= 0
            ? AppColors.success
            : AppColors.error,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = constraints.maxWidth >= 360
            ? (constraints.maxWidth - 10) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: items
              .map((item) => _MetricTile(data: item, width: tileWidth))
              .toList(),
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.data, required this.width});

  final _MetricData data;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: data.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(data.icon, size: 18, color: data.color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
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

class _ProductionCard extends StatelessWidget {
  const _ProductionCard({required this.production});

  final EconomicFinalBilanProduction production;

  @override
  Widget build(BuildContext context) {
    final unit = production.unit;
    return _SectionCard(
      title: 'Production et ventes',
      icon: Icons.inventory_2_outlined,
      children: [
        _ValueRow('Recoltes', '${production.harvestCount}'),
        _ValueRow('Lots', '${production.lotCount}'),
        _ValueRow('Ventes', '${production.salesCount}'),
        _ValueRow(
          'Quantite recoltee',
          _quantity(production.harvestedQuantity, unit),
        ),
        _ValueRow('Quantite vendue', _quantity(production.soldQuantity, unit)),
        _ValueRow(
          'Stock restant',
          _quantity(production.remainingQuantity, unit),
        ),
        _ValueRow(
          'Prix moyen',
          production.averageSalePrice == null
              ? '--'
              : '${formatNumber(production.averageSalePrice, decimals: 2)} MAD/${unit ?? 'unite'}',
        ),
      ],
    );
  }
}

class _ChargesCard extends StatelessWidget {
  const _ChargesCard({required this.charges});

  final EconomicFinalBilanCharges charges;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Composition des charges',
      icon: Icons.pie_chart_outline,
      children: [
        _ValueRow('Intrants', formatCurrencyMad(charges.intrants)),
        _ValueRow('Equipements', formatCurrencyMad(charges.equipment)),
        _ValueRow('Carburant', formatCurrencyMad(charges.fuel)),
        _ValueRow(
          'Main-d oeuvre occasionnelle',
          formatCurrencyMad(charges.occasionalLabor),
        ),
        _ValueRow(
          'Main-d oeuvre permanente',
          charges.permanentLabor == null
              ? 'Non disponible'
              : formatCurrencyMad(charges.permanentLabor),
        ),
        _ValueRow('Autres charges', formatCurrencyMad(charges.others)),
        _ValueRow('Charges de vente', formatCurrencyMad(charges.salesCharges)),
      ],
    );
  }
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.sales});

  final List<EconomicMarginSaleDetail> sales;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Ventes enregistrees',
      icon: Icons.sell_outlined,
      emptyText: 'Aucune vente rattachee a cette campagne.',
      children: sales
          .take(6)
          .map(
            (sale) => _ListLine(
              title: sale.product,
              subtitle:
                  '${_quantity(sale.quantity, sale.unit)} - ${formatDateFr(sale.date)}',
              value: formatCurrencyMad(sale.totalAmount, decimals: 0),
            ),
          )
          .toList(),
    );
  }
}

class _CostsCard extends StatelessWidget {
  const _CostsCard({required this.costs});

  final List<EconomicMarginCostDetail> costs;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Operations couteuses',
      icon: Icons.agriculture_outlined,
      emptyText: 'Aucune operation agricole rattachee a cette campagne.',
      children: costs
          .take(6)
          .map(
            (cost) => _ListLine(
              title: cost.operation,
              subtitle: formatDateFr(cost.date),
              value: formatCurrencyMad(cost.totalCost, decimals: 0),
            ),
          )
          .toList(),
    );
  }
}

class _WarningsCard extends StatelessWidget {
  const _WarningsCard({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            title: 'Points a verifier',
            icon: Icons.warning_amber_rounded,
            color: AppColors.warning,
          ),
          const SizedBox(height: 8),
          ...warnings.map(
            (warning) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                warning,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
    this.emptyText,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: title, icon: icon),
          const SizedBox(height: 10),
          if (children.isEmpty)
            Text(
              emptyText ?? 'Aucune donnee disponible.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.icon,
    this.color = AppColors.primaryDark,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ListLine extends StatelessWidget {
  const _ListLine({
    required this.title,
    required this.subtitle,
    required this.value,
  });

  final String title;
  final String subtitle;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.primaryDark),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _LockedBilanMessage extends StatelessWidget {
  const _LockedBilanMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDecoration(),
          child: Column(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.lock_outline, color: AppColors.warning),
              ),
              const SizedBox(height: 12),
              const Text(
                'Bilan final verrouille',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ErrorBilanState extends StatelessWidget {
  const _ErrorBilanState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDecoration(),
          child: Column(
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 40),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              AgriPillButton.outlined(
                label: 'Reessayer',
                icon: Icons.refresh,
                onPressed: onRetry,
                height: 44,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricData {
  const _MetricData(this.label, this.value, this.icon, this.color);

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 16,
        offset: const Offset(0, 8),
      ),
    ],
  );
}

String _quantity(num? value, String? unit) {
  if (value == null) return '--';
  final resolvedUnit = unit == null || unit.trim().isEmpty ? '' : ' $unit';
  return '${formatNumber(value, decimals: 1)}$resolvedUnit';
}
