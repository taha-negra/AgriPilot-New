import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/profile_icon_button.dart';

class MarginDetailsScreen extends StatefulWidget {
  const MarginDetailsScreen({
    super.key,
    required this.user,
    required this.parcel,
    required this.year,
  });

  final AppUser user;
  final FarmParcel parcel;
  final int year;

  @override
  State<MarginDetailsScreen> createState() => _MarginDetailsScreenState();
}

class _MarginDetailsScreenState extends State<MarginDetailsScreen> {
  final _api = EconomicMarginApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  EconomicMarginDetails? _details;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final parcelId = widget.parcel.backendId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error =
            'Cette parcelle doit etre enregistree pour afficher le detail.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final details = await _api.marginDetails(
        parcelId: parcelId,
        year: widget.year,
      );
      if (!mounted) return;
      setState(() {
        _details = details;
        _isLoading = false;
      });
    } on EconomicMarginApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement du detail de marge impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Détails marge',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _loadDetails,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _MessageCard(message: _error!)
                    else if (_details == null)
                      const EmptyState(
                        icon: Icons.analytics_outlined,
                        title: 'Aucune donnee economique',
                        subtitle:
                            'Aucune donnee economique disponible pour cette parcelle.',
                      )
                    else ...[
                      _SummaryCard(details: _details!),
                      const SizedBox(height: 12),
                      _ChargeSummaryCard(summary: _details!.chargeSummary),
                      const SizedBox(height: 12),
                      _SalesSection(sales: _details!.sales),
                      const SizedBox(height: 12),
                      _CostsSection(costs: _details!.costs),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.details});

  final EconomicMarginDetails details;

  @override
  Widget build(BuildContext context) {
    final complete = details.completeMargin;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.analytics_outlined,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      details.parcelName,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (details.culture != null) details.culture,
                        if (details.variety != null) details.variety,
                        'Campagne ${details.year ?? '-'}',
                      ].join(' - '),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusPill(status: details.status),
            ],
          ),
          const SizedBox(height: 14),
          _MetricRow(label: 'Surface', value: formatHectares(details.surface)),
          _MetricRow(
            label: 'Recettes totales',
            value: formatCurrencyMad(details.revenue),
          ),
          _MetricRow(
            label: 'Charges directes',
            value: formatCurrencyMad(details.directCosts),
          ),
          _MetricRow(
            label: 'Marge brute',
            value: formatCurrencyMad(details.grossMargin),
            valueColor: details.grossMargin >= 0
                ? AppColors.primaryDark
                : AppColors.error,
          ),
          _MetricRow(
            label: 'Marge complete',
            value: complete == null
                ? 'Non disponible'
                : formatCurrencyMad(complete),
            valueColor: complete == null
                ? AppColors.muted
                : (complete >= 0 ? AppColors.primaryDark : AppColors.error),
          ),
          if (complete == null) ...[
            const SizedBox(height: 8),
            const Text(
              "La marge complete n'est pas disponible car les coûts fixes ne sont pas encore calcules.",
              style: TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChargeSummaryCard extends StatelessWidget {
  const _ChargeSummaryCard({required this.summary});

  final EconomicMarginChargeSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Synthese des charges',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: 'Intrants',
            value: formatCurrencyMad(summary.intrants),
          ),
          _MetricRow(
            label: 'Equipements',
            value: formatCurrencyMad(summary.equipment),
          ),
          _MetricRow(
            label: 'Carburant',
            value: formatCurrencyMad(summary.fuel),
          ),
          _MetricRow(
            label: "Main-d'oeuvre occasionnelle",
            value: formatCurrencyMad(summary.occasionalLabor),
          ),
          _MetricRow(
            label: "Main-d'oeuvre permanente imputee",
            value: summary.permanentLabor == null
                ? 'Non disponible'
                : formatCurrencyMad(summary.permanentLabor),
          ),
          _MetricRow(label: 'Autres', value: formatCurrencyMad(summary.others)),
        ],
      ),
    );
  }
}

class _SalesSection extends StatelessWidget {
  const _SalesSection({required this.sales});

  final List<EconomicMarginSaleDetail> sales;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Ventes',
      emptyIcon: Icons.point_of_sale_outlined,
      emptyTitle: 'Aucune vente',
      emptySubtitle: 'Aucune vente enregistree pour cette parcelle.',
      isEmpty: sales.isEmpty,
      children: [
        for (final sale in sales) ...[
          _LineCard(
            icon: Icons.point_of_sale_outlined,
            title: sale.product,
            date: sale.date,
            amount: sale.totalAmount,
            lines: [
              '${formatNumber(sale.quantity, decimals: 2)} ${sale.unit}',
              '${formatCurrencyMad(sale.unitPrice, decimals: 4)} / ${sale.unit}',
              if (sale.coutRevientUnitaire != null)
                'Cout revient : ${formatCurrencyMad(sale.coutRevientUnitaire, decimals: 4)} / ${sale.unit}',
              if (sale.chargesVenteUnitaire != null &&
                  sale.chargesVenteUnitaire! > 0)
                'Charges unit. : ${formatCurrencyMad(sale.chargesVenteUnitaire, decimals: 4)} / ${sale.unit}',
              if (sale.margeNetteUnitaire != null)
                'Marge nette unit. : ${formatCurrencyMad(sale.margeNetteUnitaire, decimals: 4)} / ${sale.unit}',
              if (sale.client != null) 'Client : ${sale.client}',
              if ((sale.chargesVente ?? 0) > 0)
                'Charges : ${formatCurrencyMad(sale.chargesVente)}',
              if ((sale.montantNet ?? 0) > 0)
                'Net : ${formatCurrencyMad(sale.montantNet)}',
            ],
          ),
          if (sale != sales.last) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _CostsSection extends StatelessWidget {
  const _CostsSection({required this.costs});

  final List<EconomicMarginCostDetail> costs;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Coûts des opérations',
      emptyIcon: Icons.agriculture_outlined,
      emptyTitle: 'Aucun coût',
      emptySubtitle: 'Aucun coût enregistre pour cette parcelle.',
      isEmpty: costs.isEmpty,
      children: [
        for (final cost in costs) ...[
          _LineCard(
            icon: Icons.agriculture_outlined,
            title: cost.operation,
            date: cost.date,
            amount: cost.totalCost,
            lines: [
              'Intrants : ${formatCurrencyMad(cost.inputCost)}',
              'Equipements : ${formatCurrencyMad(cost.equipmentCost)}',
              'Carburant : ${formatCurrencyMad(cost.fuelCost)}',
              "Main-d'oeuvre : ${formatCurrencyMad(cost.laborCost)}",
              'Autres : ${formatCurrencyMad(cost.otherCost)}',
            ],
          ),
          if (cost != costs.last) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.isEmpty,
    required this.children,
  });

  final String title;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final bool isEmpty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          if (isEmpty)
            EmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              subtitle: emptySubtitle,
            )
          else
            ...children,
        ],
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.icon,
    required this.title,
    required this.date,
    required this.amount,
    required this.lines,
  });

  final IconData icon;
  final String title;
  final String? date;
  final double amount;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FCFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E9E4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDateFr(date),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  formatCurrencyMad(amount),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      line,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final isFinal = status.toUpperCase() == 'FINAL';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isFinal ? AppColors.primaryLight : const Color(0xFFFFF5D8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isFinal ? 'Final' : 'Provisoire',
        style: TextStyle(
          color: isFinal ? AppColors.primaryDark : AppColors.warning,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueColor = AppColors.text,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 6),
      ),
    ],
  );
}
